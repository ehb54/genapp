# GenApp messaging lifecycle

[Issue #109](https://github.com/ehb54/genapp/issues/109) covers safe startup,
shutdown and recovery. These instructions apply to newly generated Linux
applications. Existing container entry points and health scripts require a
separate, coordinated rollout.

## Requirements

- Generate the HTML5 backend utilities, including for a UI2 application.
  UI2-only generation does not update these scripts. Verify the generated files
  in a clean staging directory before replacing an existing generation.
- Use a single unprivileged service account with Linux procfs, Python 3.9+
  (standard library), PHP CLI with pcntl and the existing messaging dependencies,
  and a working MongoDB connection. The TCP executable must be built for the
  target. Place it at `util/msg-tcpserver` or set `GENAPP_TCP_BINARY` to its
  absolute path. The generated Go source and TCP protocol are unchanged.
- Configure an absolute, trusted, service-writable local `lockdir` (default
  `/var/run/genapp`). Prefer a volatile runtime directory. Do not share
  it across unrelated hosts or map it to a public web directory. The owner
  creates a private `messaging-<zmqport>` directory under it. Keep the same
  user, config path, lock directory and port assignment for all operations.
  Stop the old instance before changing any of these.
- The default `messaging.profile` is `full`. It requires WebSocket, UDP, TCP
  and keepalive. Only a development system that intentionally omits the
  other three workers should specify `websocket-only`. Missing programs
  never trigger automatic fallback.

## Operation

Run from the generated HTML5 util directory as the service user. These
commands all address the same supervisor.

```sh
./services.php start
./services.php status
./services.php restart
./services.php stop
```

The PHP CLI hands off to Python. `ws_start.sh` accepts the same verbs and
defaults to `start`. The SysV wrapper `rc.genapp` invokes it through
`runuser` as genapp. Status prints a JSON map of worker names and diagnostic
PIDs and returns nonzero for an unavailable or unhealthy controller. A
duplicate start fails without modifying the running workers.

For a container, use `exec ./ws_start.sh foreground` under the service user
or supervise that command as one long-lived child alongside other services.
Use an init process that reaps orphans. Forward SIGTERM, allow time for
shutdown and wait for the supervisor. Treat unexpected exit as service
failure. Run `./services.php status` under the same identity as part of
the container health check. Keep the site-specific database, HTTP, mail
and routing checks. Replace checks for the old PID files during migration.

Do not run the legacy launcher alongside this one. In a disposable copy,
first stop the old workers through their original owner, check for remaining
listeners, and change the launcher and health checks together. Preserve the
prior image, generated app, service definitions and configuration for
rollback. To revert, stop the new supervisor, verify the ports are free and
restore those components together. Never use the old PID-based stop routine
to control supervised children.

## Ownership and readiness

The supervisor takes a nonblocking exclusive flock on the stable instance
directory. Only its owner may retire a stale control socket. The private
Unix socket validates peer credentials and the application configuration
path. Worker processes do not inherit the ownership descriptor. Each launch
uses fresh private metadata, including a minimal TCP configuration containing
messaging settings and the per-run lock directory. Old PHP links and TCP PID
files are ignored. Only the supervisor signals its own uncollected children.
Linux parent-death signaling covers abrupt supervisor loss.

The WebSocket worker waits for MongoDB to respond to a ping with the modern
driver. The controller checks worker-owned socket inodes, the keepalive
registration and a WebSocket upgrade before reporting ready. The startup
deadline is 30 seconds. It limits service startup, not scientific jobs or
browser rendering. On a worker exit the supervisor terminates remaining
children, waits up to five seconds, escalates for its own remaining children
and exits with an error. The outer service manager owns restart policy.

If startup fails, inspect `supervisor.log` and the role logs in the private
instance directory, or the foreground command's stderr. Check the binary path,
service identity, local permissions, dependency availability, MongoDB and
occupied ports. Do not remove locks or signal a recorded PID. A hard kill
can leave a private workers directory behind. It is not reused. Review
residual files offline and include the runtime directory in local log and
storage management.

## Isolated qualification

Run `prove t/unit_tests/messaging_lifecycle.t` on Linux. For release checks,
use a disposable, network-disabled container, empty private database and
spool, no production mounts, no published ports, and loopback messaging.
Use a clean generated backend and the deployed TCP binary. Verify:

1. Start, status, duplicate start, restart and stop. Leave old PID metadata
   pointing at an unrelated live test process and verify it survives.
2. Reject a missing binary. Kill each test worker separately, then the
   supervisor. Confirm no workers survive and restart successfully.
3. Run two instances with distinct ports. Reject a stop request from an
   unrelated app sharing the first instance's state. Check reduced mode.
4. Start in foreground, restart cleanly and abruptly stop and start the
   disposable container repeatedly. Confirm one process per role, including
   when MongoDB must recover after unclean shutdown.
5. Subscribe to a fresh WAMP topic, send a UDP progress event, disconnect,
   reconnect and subscribe again, send a TCP final event and verify the
   payloads. A successful status command alone does not prove delivery.

The 2026-12-28 isolated run passed these checks, including three consecutive
forced restarts after adding the MongoDB readiness check. This used a test
entry point with the Zazzie3 image and the existing TCP executable. Browser
submission, rendered progress and final results on an authenticated test
project remain separate release checks before production adoption.
