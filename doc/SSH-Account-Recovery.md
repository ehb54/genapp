# SSH account recovery for a local-password account

Recovery corrects a registered email address after the site owner has independently verified the account owner and approved the destination. The terminal operator must also prove access to that mailbox. A request in chat, a reachable mailbox or an ordinary SSH login alone does not enroll an operator.

## Installation and enrollment

This tool is opt-in. It has no web entry point. The supported host is Linux with OpenSSH, a named operator, sudo, an audit login UID, Python 3.8 or later, and Docker at `/usr/bin/docker`. Start a direct interactive SSH login with a terminal. A login through a detached terminal multiplexer may lack the SSH process ancestry required by the launcher.

1. Install `sbin/genapp-account-recovery` as a root-owned executable at `/usr/local/sbin/genapp-account-recovery` on the host. Protect it and its parent directories against modification by operators. Grant the named operator sudo access to this command only, using the site's normal authentication policy, environment reset and **NOSETENV**. Keep verification input out of sudo I/O recording and terminal transcripts. Operators do not need Docker socket access, a root shell, or a writable application checkout.
2. Install `tools/account_recovery/recover.php` at `/usr/local/libexec/genapp/account-recovery.php` outside the container's document root. Use root-owned code with a dedicated unprivileged, non-login container identity named `genapp-recovery`, separate from the web service. The container needs PHP CLI 7.4 or later with POSIX, process execution, and the same generated application database and mail dependencies as the web handlers. The recovery identity must be able to read the installed helpers and mail configuration. Use trusted, administrator-maintained code directories and a system-managed PHP configuration. Do not grant the operator a way to execute arbitrary commands as that identity.
3. Deploy the regenerated login handlers and `ajax/ga_password_reset.php` together before enabling recovery. Verify the database backup through the site's existing procedures. Test with a disposable local-password account and controlled mailbox first.
4. Create the private host audit directory with `sudo install -d -o root -g root -m 0700 /var/lib/genapp-account-recovery`. Install matching root-owned policies at `/etc/genapp/account-recovery.json` on the host and in the application container. Protect parent directories and files against group or other writes. Limit read access to root on the host and root plus the recovery identity in the container. Avoid exposing these files through the web server. Use separate enrollment for each approved operator, application, account and verified destination. The recovery command cannot add an enrollment.
5. The host appends private audit records to `/var/lib/genapp-account-recovery/audit.jsonl`, mode 0600, and flushes the authorization record before accepting a change. Use the site's protected log retention and rotation policy. Remove the enrollment on both systems when the approved operation is complete.

Example policy for a disposable installation:

```json
{
  "demo": {
    "container": "demo-runtime",
    "ajax": "/srv/demo/output/html5/ajax",
    "local_password_recovery": true,
    "external_identity_fields": ["deployment_subject"],
    "operators": {
      "fixture_operator": {"fixture_admin": "verified@example.test"}
    }
  }
}
```

Use the generated PHP application's canonical directory for `ajax`. For each deployment, enumerate any additional account fields identifying externally managed identities in `external_identity_fields`. Use an empty list only for a site with no additional markers. The tool also checks native Google and Globus identity markers, suspension and approval state, and the deployment's external-auth policy when installed. Enable this policy only for accounts whose email and password are managed locally.

## Operator sequence

From your named SSH login, run the following for an enrolled disposable account. Enter the approved destination when prompted.

```sh
sudo /usr/local/sbin/genapp-account-recovery preview demo fixture_admin
sudo /usr/local/sbin/genapp-account-recovery recover demo fixture_admin
```

Preview shows masked addresses and the pending-reset state. Recover takes a new snapshot, asks before sending a verification code, then requests that code with terminal echo disabled. Check the application, account and operation ID in the verification email. The code is valid for ten minutes and one attempt in that running operation. Confirm once more to commit. Closing the terminal before confirmation discards the challenge. Recovery rechecks enrollment and account state before writing.

The correction records email history and the operator's operation ID, revokes the previous pending reset and preserves the permanent password and account membership. The fresh one-hour, single-use reset goes through the application's configured mail transport. An earlier reset already used to authenticate may have established a session; account recovery does not revoke existing sessions. Use the site's incident process when session revocation is needed.

## Interrupted operations

If the account changed, start with a new preview. If correction committed and fresh mail submission failed, preview the corrected address and run:

```sh
sudo /usr/local/sbin/genapp-account-recovery retry demo fixture_admin
```

Retry requires the recorded correction, re-verifies the same enrolled mailbox, and refuses to replace a still-valid pending reset. After an interruption during mail handoff, check the inbox and expiry before retrying. A successful mail handoff establishes submission to transport. Delivery must be verified at the mailbox. A successful login using the existing password cancels a pending reset.

Use the operation ID to reconcile interrupted work against the host audit records and account history. A start or authorization record alone does not establish completion. Passwords, verification codes and reset hashes must never be copied into the audit log, support ticket or terminal arguments.
