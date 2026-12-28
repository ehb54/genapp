#!/usr/bin/env python3
"""One Linux owner per GenApp messaging instance. No signals from PID files."""
import base64
import ctypes
import fcntl
import hashlib
import json
import os
from pathlib import Path
import select
import shutil
import signal
import socket
import stat
import struct
import subprocess
import sys
import tempfile
import time

UTIL = Path(sys.argv[0]).resolve().parent
CONFIG = Path("__appconfig__")
CONTROL = "control.sock"
START_LIMIT = 30
STOP_LIMIT = 5
stopping = False


def configure():
    global settings, profile, ports, instance
    config = json.loads(CONFIG.read_text())
    instance = hashlib.sha256(os.fsencode(CONFIG.resolve())).hexdigest().encode()
    settings = config["messaging"]
    profile = settings.get("profile", "full")
    if profile not in ("full", "websocket-only"):
        raise ValueError("unknown messaging profile")
    keys = ["wsport", "zmqport"]
    if profile == "full":
        keys.extend(["udpport", "tcpport", "tcprport"])
    ports = {key: int(settings[key]) for key in keys}
    if not all(0 < port <= 65535 for port in ports.values()):
        raise ValueError("invalid messaging port")
    tcp_ports = [ports[k] for k in ports if k != "udpport"]
    if len(set(tcp_ports)) != len(tcp_ports):
        raise ValueError("TCP listener ports must be distinct")
    base = Path(config.get("lockdir", "/var/run/genapp"))
    if not base.is_absolute() or base.stat().st_mode & stat.S_IWOTH:
        raise ValueError("use a trusted absolute lock directory")
    state = base / ("messaging-%d" % ports["zmqport"])
    state.mkdir(mode=0o700, exist_ok=True)
    info = state.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.geteuid() or info.st_mode & 0o077:
        raise ValueError("unsafe messaging state directory")
    os.chdir(state)


def command_set():
    php = shutil.which("php")
    if not php:
        raise ValueError("PHP CLI unavailable")
    commands = {"ws": [php, "msg-wsserver.php"]}
    if profile == "full":
        for name, script in (("udp", "msg-udpserver.php"), ("keepalive", "msg-keepalive.php")):
            commands[name] = [php, script]
        tcp = Path(os.environ.get("GENAPP_TCP_BINARY", UTIL / "msg-tcpserver"))
        if not tcp.is_absolute() or not tcp.is_file() or not os.access(tcp, os.X_OK):
            raise ValueError("missing executable TCP worker: " + str(tcp))
        commands["tcp"] = [str(tcp)]
    for cmd in commands.values():
        if len(cmd) == 2 and not (UTIL / cmd[1]).is_file():
            raise ValueError("missing worker " + cmd[1])
    return commands


def listeners():
    # Match listening socket inodes to our children, never just a port number.
    result = {}
    for table in ("tcp", "tcp6", "udp", "udp6"):
        path = Path("/proc/net") / table
        if not path.exists():
            continue
        for line in path.read_text().splitlines()[1:]:
            fields = line.split()
            if fields[3] == ("0A" if table.startswith("tcp") else "07"):
                key = (table[:3], int(fields[1].split(":")[1], 16))
                result.setdefault(key, set()).add("socket:[" + fields[9] + "]")
    return result


def expected():
    roles = {"wsport": "ws", "zmqport": "ws", "udpport": "udp",
             "tcpport": "tcp", "tcprport": "tcp"}
    return {("udp" if key == "udpport" else "tcp", port): roles[key]
            for key, port in ports.items()}


def bound(children, run):
    sockets = listeners()
    owned = {}
    for role, child in children.items():
        if child.poll() is not None:
            return False
        try:
            if role == "keepalive":
                link = run / ("msg-keepalive-%d.lock" % ports["zmqport"])
                if not link.is_symlink() or os.readlink(link) != f"/proc/{child.pid}":
                    return False
            owned[role] = {os.readlink(fd) for fd in Path(f"/proc/{child.pid}/fd").iterdir()}
        except FileNotFoundError:
            return False
    return all(sockets.get(key, set()) & owned[role] for key, role in expected().items())


def handshake():
    # A real upgrade request, without injecting a synthetic job into MongoDB.
    token = base64.b64encode(os.urandom(16)).decode()
    magic = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
    accept = base64.b64encode(hashlib.sha1((token + magic).encode()).digest())
    with socket.create_connection(("127.0.0.1", ports["wsport"]), timeout=1) as conn:
        conn.sendall(("GET / HTTP/1.1\r\nHost: localhost\r\nConnection: Upgrade\r\n"
                      "Upgrade: websocket\r\nSec-WebSocket-Version: 13\r\n"
                      "Sec-WebSocket-Protocol: wamp\r\nSec-WebSocket-Key: "
                      + token + "\r\n\r\n").encode())
        buf = b""
        while b"\r\n\r\n" not in buf and len(buf) < 8192:
            chunk = conn.recv(2048)
            if not chunk:
                return False
            buf += chunk
        return buf.startswith(b"HTTP/1.1 101 ") and accept in buf.split(b"\r\n\r\n")[0]


def terminate(*_):
    global stopping
    stopping = True


def stop_children(children):
    deadline = time.monotonic() + STOP_LIMIT
    for child in children.values():
        if child.poll() is None:
            child.terminate()
    for child in children.values():
        try:
            child.wait(timeout=max(0, deadline - time.monotonic()))
        except subprocess.TimeoutExpired:
            child.kill()
            child.wait()


def launch(children, run, commands):
    if listeners().keys() & expected().keys():
        raise ValueError("messaging port already occupied; check for another owner")
    owner = os.getpid()
    libc = ctypes.CDLL(None)

    def tie_lifetime():
        # Single-threaded process. Close the fork/prctl race on Linux.
        if libc.prctl(1, signal.SIGKILL, 0, 0, 0) or os.getppid() != owner:
            os._exit(125)

    if "tcp" in commands:
        config = run / "tcp.json"
        config.write_text(json.dumps({"lockdir": str(run), "messaging": settings}))
        commands["tcp"].append(str(config))
    for role, command in commands.items():
        if stopping:
            return
        with open(role + ".log", "wb") as log:
            children[role] = subprocess.Popen(
                command, cwd=UTIL, env=dict(os.environ, GENAPP_WORKER_LOCKDIR=str(run)),
                stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT,
                close_fds=True, preexec_fn=tie_lifetime)


def check_children(children):
    for role, child in children.items():
        if child.poll() is not None:
            raise ValueError(f"{role} exited ({child.returncode}); inspect {role}.log")


def serve(server, children, run):
    deadline = time.monotonic() + START_LIMIT
    while not stopping:
        check_children(children)
        if time.monotonic() >= deadline:
            raise ValueError("worker readiness deadline expired")
        if bound(children, run):
            try:
                if handshake():
                    break
            except OSError:
                pass
        time.sleep(0.1)
    if stopping:
        return
    server.bind(CONTROL)
    server.listen(8)
    print("ready", profile, flush=True)
    while not stopping:
        check_children(children)
        if not select.select([server], [], [], 0.25)[0]:
            continue
        conn, _ = server.accept()
        with conn:
            conn.settimeout(1)
            try:
                owner, _, request = conn.recv(128).partition(b' ')
                if owner != instance:
                    conn.sendall(b'wrong instance')
                    continue
                if request == b"stop":
                    terminate()
                    conn.sendall(b"stopping")
                elif request == b"status":
                    if bound(children, run):
                        summary = {k: p.pid for k, p in children.items()}
                        conn.sendall(json.dumps(summary).encode())
                    else:
                        conn.sendall(b"unhealthy")
            except OSError:
                continue


def supervise():
    signal.signal(signal.SIGTERM, terminate)
    signal.signal(signal.SIGINT, terminate)
    owner = os.open(".", os.O_RDONLY | os.O_DIRECTORY)
    try:
        fcntl.flock(owner, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        raise ValueError("messaging already owned")
    # Only the lock holder can retire a stale control socket.
    path = Path(CONTROL)
    if os.path.lexists(path):
        info = path.lstat()
        if not stat.S_ISSOCK(info.st_mode) or info.st_uid != os.geteuid():
            raise ValueError("unexpected control path")
        path.unlink()
    children = {}
    commands = command_set()
    with tempfile.TemporaryDirectory(prefix="workers-", dir=os.getcwd()) as scratch:
        run = Path(scratch)
        with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as server:
            try:
                launch(children, run, commands)
                serve(server, children, run)
            finally:
                stop_children(children)
                if server.getsockname():
                    path.unlink(missing_ok=True)
    os.close(owner)


def request(action):
    with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as conn:
        conn.settimeout(2)
        conn.connect(CONTROL)
        pid, uid, _ = struct.unpack("3i", conn.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
        if uid != os.geteuid() or pid <= 0:
            raise ValueError("ambiguous controller identity")
        conn.sendall(instance + b" " + action.encode())
        return conn.recv(4096).decode()


def stop():
    try:
        if request("stop") != "stopping":
            raise ValueError("stop refused")
    except (ConnectionRefusedError, FileNotFoundError):
        pass
    deadline = time.monotonic() + STOP_LIMIT + 3
    with_lock = os.open(".", os.O_RDONLY | os.O_DIRECTORY)
    try:
        while True:
            try:
                fcntl.flock(with_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                return
            except BlockingIOError:
                if time.monotonic() >= deadline:
                    raise ValueError("owner has not released the instance")
                time.sleep(0.1)
    finally:
        os.close(with_lock)


def start():
    with open("supervisor.log", "ab") as log:
        child = subprocess.Popen([sys.executable, str(UTIL / "messaging_supervisor.py"), "foreground"],
                                 stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                 stderr=log, start_new_session=True, close_fds=True)
        if select.select([child.stdout], [], [], START_LIMIT + 5)[0]:
            line = child.stdout.readline()
            if line.startswith(b"ready "):
                print(line.decode().strip())
                return
        stop_children({"supervisor": child})
        raise ValueError("startup failed; inspect " + str(Path.cwd() / "supervisor.log"))


def main():
    os.umask(0o077)
    action = sys.argv[1] if len(sys.argv) == 2 else ""
    if action not in ("status", "start", "stop", "restart", "foreground"):
        raise ValueError("usage: services.php status|start|stop|restart|foreground")
    configure()
    if action == "foreground":
        supervise()
    elif action == "status":
        reply = request("status")
        if not reply.startswith("{"):
            raise ValueError(reply or "no controller response")
        print(reply)
    else:
        if action in ("stop", "restart"):
            stop()
        if action in ("start", "restart"):
            start()


try:
    main()
except (KeyError, OSError, ValueError) as error:
    sys.exit(f"messaging: {error}")
