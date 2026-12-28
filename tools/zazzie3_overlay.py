#!/usr/bin/env python3
"""Check the Zazzie3 boot policy against immutable Git objects under the updater lock."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
import tempfile


# Explicit policy: never accept a reduced list supplied by the deployment target.
PROTECTED = (
    "languages/html5/sys/cached_results.php",
    "languages/html5/sys/ga_db_lib_v7.php",
    "languages/html5/sys/ga_filter.php",
    "languages/html5/sys/ga_filter_type.json",
    "languages/html5/sys/joblog.php",
    "languages/html5/sys/mail.php",
    "languages/html5/sys/sys_captcha.php",
    "languages/html5/sys/sys_file_manager_run.php",
    "languages/html5/sys/sys_files.php",
    "languages/html5/sys/sys_jobmonitor.php",
    "languages/html5/sys/sys_jobs2.php",
    "languages/html5/sys/sys_managejob.php",
    "languages/html5/sys/sys_manageusers.php",
    "languages/html5/sys/sys_pull.php",
    "languages/html5/sys/sys_user_config.php",
    "languages/html5/sys/sys_userslist.php",
    "languages/html5/util/jobs_history_web.php",
    "languages/ui2/add/js/ui2.js",
    "modules/sys_pull.json",
    "t/html5_smtp_notifications.t",
    "t/php_web_workflows.t",
    "t/unit_tests/ui2_runtime_logic.t",
    "tools/run_php_compatibility.pl",
)


def git(*args):
    return subprocess.check_output(["git", "--no-replace-objects", *args])


def require(condition, reason):
    if not condition:
        raise SystemExit("Zazzie3 integrity check failed: " + reason)


def expected(commit, check_files=False):
    require(re.fullmatch("[0-9a-f]{40}", commit), "full commit ID required")
    if check_files:
        require(git("rev-parse", "HEAD").decode().strip() == commit, "wrong HEAD")
    entries = []
    for name in PROTECTED:
        mode = git("ls-tree", commit, "--", name).split(b" ", 1)[0]
        require(mode in (b"100644", b"100755"), f"missing or non-file {name} at {commit}")
        digest = hashlib.sha256(git("cat-file", "blob", commit + ":" + name)).hexdigest()
        if check_files:
            path = Path(name)
            require(path.is_file() and path.resolve() == path.absolute(), f"unsafe path {name}")
            require(hashlib.sha256(path.read_bytes()).hexdigest() == digest,
                    f"deployed bytes differ from {commit} for {name}")
        entries.append(f"{digest}  {name}\n")
    return "".join(entries).encode()


def check(path, data):
    require(not path.is_symlink() and path.is_file(), f"missing or unsafe {path}")
    require(path.read_bytes() == data, f"{path} does not match approved Git content")


def publish(path, data, *, backup=False):
    # Same directory for atomic replacement. Never overwrite a prior backup.
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        source = Path(tmp.name)
        try:
            tmp.write(data)
            tmp.flush()
            os.fchmod(tmp.fileno(), 0o600 if backup else 0o644)
            os.fsync(tmp.fileno())
            if backup:
                os.link(source, path)
            else:
                os.replace(source, path)
        finally:
            source.unlink(missing_ok=True)
    fd = os.open(path.parent, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["prepare", "install", "verify", "restore"])
    parser.add_argument("commit")
    parser.add_argument("--previous")
    parser.add_argument("--manifest", type=Path, default=Path("/opt/pin/overlay.sha256"))
    args = parser.parse_args()
    path = args.manifest.absolute()
    require(path.parent.resolve() == path.parent and path.parent.is_dir(), "unsafe pin directory")
    require(path.is_file() and not path.is_symlink(), "missing or unsafe manifest")
    if args.action == "prepare":
        previous = git("rev-parse", "HEAD").decode().strip()
        old = expected(previous, check_files=True)
        check(path, old)
        expected(args.commit)  # Reject incomplete targets before checkout.
        backup = path.with_name(path.name + "." + previous)
        if not backup.exists():
            publish(backup, old, backup=True)
        check(backup, old)
        print("Verified previous manifest:", backup)
        return

    data = expected(args.commit, check_files=True)
    if args.action == "install":
        require(args.previous, "install requires --previous")
        old = expected(args.previous)
        check(path.with_name(path.name + "." + args.previous), old)
        check(path, old)
        if old != data:
            publish(path, data)
    elif args.action == "restore":
        # Caller has already restored the clean source checkout under the lock.
        backup = path.with_name(path.name + "." + args.commit)
        check(backup, data)
        publish(path, data)
    check(path, data)
    print(f"Verified {len(PROTECTED)} pinned files at {args.commit}")


if __name__ == "__main__":
    main()
