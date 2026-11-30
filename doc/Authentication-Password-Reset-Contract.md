# Authentication Password Reset Contract

The HTML5 system-login handlers provide the password-reset contract for GenApp
applications. It applies equally to ordinary, Globus, and Google login
templates when the account uses a local password.

## Invariants

- A reset request must not replace or expire the current password.
- Reset credentials use `random_bytes()` and are stored only as a password hash.
- A pending reset records its hash, expiry, request time, and request IP in the
  user record. The expiry is one hour after creation.
- An explicit mail-submission failure removes the matching pending reset. A
  mail transport accepting a message for later delivery never invalidates the
  current password.
- The current password remains valid while a reset is pending. A successful
  current-password login cancels the pending reset.
- An unexpired pending credential may authenticate once. That login promotes
  its hash into the existing one-use password flow, removes the pending-reset
  fields, clears failed-login state, and requires the user to change password.
- Expired pending credentials do not authenticate.
- In the UI2 local login form, selecting **Forgot password** requires a valid
  user ID and clears and disables the password and its visibility control.
  **Request password reset** submits `forgotpassword=on` and omits the password.
  Clearing the checkbox restores ordinary password validation. A failed reset
  submission displays the error and leaves reset mode available for retry.
- After UI2 receives an accepted reset response, it must return the login form
  to ordinary-login mode before the next submission: clear the reset control
  and password, preserve the user id, and focus the password field.
- An authenticated login response includes `-close` only when the ordinary
  login dialog may close. An authenticated response without `-close` requires
  the user to change the password before continuing.
- UI2 must route that response into the existing Settings password-change flow,
  keep the required change visible until it succeeds or the user logs off, and
  resume pending post-login navigation only after success.

## Compatibility and testing

The existing login request shape, status keys, user-record password hash, and
Settings password-change flow remain unchanged. Do not add application-specific
reset paths or a second account store. Maintain executable coverage for failed
mail, accepted mail, permanent-password cancellation, pending-credential
promotion, expiry, the three login-template variants, the UI2 reset-to-login
transition, ordinary-login close behavior, and the required password-change
handoff.

## Operator-assisted address correction

A separately installed SSH operator tool may request a reset after verifying a
site-enrolled operator, application, account and recovery destination. It must
verify the proposed mailbox during the operation and require explicit approval
before committing. Preview must not mutate the account or send mail.

An address correction atomically records the previous address and operation
identity, replaces the registered address and revokes the old pending reset.
The permanent password, role and group memberships survive. Shared reset
issuance and redemption require a database update which actually matches the
observed account state. A stale login cannot promote a concurrently revoked
credential. Every local-password login template uses the same reset helper.

Fresh mail submission follows the ordinary reset lifecycle. Explicit failure
removes only the matching new pending reset. Retrying delivery uses the verified
new address. The host keeps a restricted audit and the CLI emits no credentials.
See [SSH account recovery](SSH-Account-Recovery.md) for provisioning, eligibility,
operator use, interruption handling and mailbox acceptance.
