# Zazzie3 release integrity

Follow-up to [GenApp #109](https://github.com/ehb54/genapp/issues/109).

## What the updater protects

The container checks `/opt/pin/overlay.sha256` at startup from `/src/genapp`.
The 23 paths in `tools/zazzie3_overlay.py` are the reviewed policy for this image.
Changing this list requires review alongside the image boot policy. It covers
a subset of GenApp core. It does not attest to generated assets, the entire
image, application settings or user data.

The Mini supplies the helper through the existing SSH stream, so the first
upgrade works even if the deployed revision lacks the helper. The container
needs Python 3.8+, Bash, Git, flock and GNU sha256sum. The target must already
have the expected manifest and a matching checkout. A missing or divergent
manifest is a stop condition. Investigate it against the prior approved build
before proceeding. Never build the trust list by hashing whatever is on disk.

## Release procedure

1. Identify the reviewed full Git SHA reachable from the intended published
   branch. Select the corresponding Mini checkout and review its deployment
   tools. Verify the target image uses the expected boot policy.
2. Rehearse on an approved isolated copy with private storage, disabled
   external networking, no real credentials, and no shared production mounts.
   Use the same image and the same helper with the approved test target.
   Provide a local Git mirror and offline dependencies for this copy.
3. On the selected target the updater locks the checkout, verifies the prior
   manifest byte for byte against HEAD and the working files, checks the
   target tree, and preserves the old manifest as
   `/opt/pin/overlay.sha256.<previous-full-sha>`. An existing backup must
   match and is never overwritten. Keep the previous application build and
   configuration with the release recovery records outside the container.
4. After fast-forward, the updater checks all deployed bytes against the
   selected commit and atomically replaces the manifest in its own directory.
   The SHA-256 values come from Git blobs. Both the helper and the image's
   checksum command must pass. This also applies to `--check-only`, which
   updates core without regenerating the app. Generation runs the checks
   again after cleanup.
5. Restart **only the isolated copy**. Exercise the actual boot command.
   Require healthy Docker status, successful manifest validation, MongoDB
   ping, Postfix, Apache, messaging workers and listeners, and HTTP success
   for UI2 and its React asset. Check the generated build receipt when
   regeneration was requested. Rehearse rollback below before signing off.
6. Only after the rehearsal passes, run the separately authorized normal
   release with the same SHA and generation scope. Confirm unchanged container
   identity and run the deployment contract checks. The updater never restarts
   a container. A successful update alone is not proof of restart readiness.

## Rollback and interruptions

Keep a clean source checkout and the exact earlier revision available.
The source checkout and pin file are separate filesystem operations.
An interruption between them can cause the next boot to refuse startup.
Stop concurrent deployments and keep traffic off a failed candidate.
Under the same `.git/zazzie3-update.lock` exclusive lock, inspect the current
HEAD, saved manifest, and working changes before choosing recovery.

- For rollback, restore the prior approved checkout using a non-destructive
  release rollback procedure. Restore or regenerate the matching application
  output and settings if they changed. From the core directory, invoke
  `python3 /path/to/reviewed/zazzie3_overlay.py restore "$previous_sha"`
  using the helper from the Mini. It requires matching HEAD, actual bytes and
  exact saved manifest. Never use a backup from a different revision.
- If interrupted after checkout and before publication, first verify the new
  HEAD is the reviewed target. With the old manifest and backup still intact,
  the helper's `install "$target_sha" --previous "$previous_sha"` completes
  the interrupted step. If already published, use `verify "$target_sha"`.
- Run `sha256sum --quiet -c /opt/pin/overlay.sha256` from the checkout and
  repeat the isolated boot and service checks. Keep both release records.
  Do not delete locks, lower integrity checks, or regenerate hashes from
  unverified files to get through startup.

## Isolated qualification on 2026-12-28

The disposable test used the Zazzie3 image, original boot and health
scripts, an offline Git bundle, a private empty MongoDB and Postfix spool,
loopback messaging and the bundled example application. It had no network
attachment, published ports or shared volumes. The entrypoint used the
image boot script directly after fixture setup. This excludes external proxy,
authenticated jobs, and live data migration.

- An incompatible earlier checkout lacking a protected path was rejected.
- Both check-only and UI2 generation advanced from `57a5fdc0` to
  `3241e08f` and verified all 23 entries. The generated application passed
  126 handler syntax and 41 metadata checks.
- The container restarted healthy with four messaging processes. The release
  receipt and the UI2 and React bytes fetched over loopback matched the target.
- In the disposable clean checkout, the rollback used the shared deployment
  lock, `git reset --keep` to the saved earlier SHA, the helper's `restore`
  operation, and regeneration of the earlier UI2 assets. The original
  manifest and both asset digests matched exactly. The rollback boot passed
  the same health checks. No running site was restarted.
