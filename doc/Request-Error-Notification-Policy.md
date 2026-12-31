# Request error notifications

[GenApp issue #110](https://github.com/ehb54/genapp/issues/110)

GenApp generates `ajax/request_guard.php` alongside `ajax/mail.php`. The ordinary module, licensed module and uploader templates use the same helper. Regenerate and install the HTML5 handlers and helper together. UI2 installations that share these handlers need the updated HTML5 output too.

## When email is suppressed

Only an empty GET with a confirmed anonymous PHP session is log-only. It must have no query string, parsed fields, files, indicated body or transfer encoding. The guard checks every session window because an empty request has no window selector. An active session containing only a request counter and windows with empty logins qualifies. A logged-in window, unavailable session or unfamiliar session state preserves notification.

The rejection returns HTTP 400 and JSON with `_status` set to `failed` and an `error` message. Each rejection writes one application log event containing a generated handler name, status and fixed diagnostic. The guard omits request values, filenames, session identifiers and credentials. Existing administrator mail formatting is unchanged.

## Other failures

| Condition | HTTP status | Administrator email |
| --- | --- | --- |
| Authenticated or uncertain empty GET, empty POST, other empty method | 400 | Yes |
| Missing form fields or undecodable body | 400 | Yes |
| POST discarded above a positive post_max_size limit | 413 | Yes |
| PHP or form file size limit | 413 | Yes |
| Partial upload | 400 | Yes |
| Temporary storage, file write, extension or file move failure | 500 | Yes |

An unselected file control alone is not a transfer failure. Existing field validation, transfer auditing and job cleanup remain in the normal populated submission path. The guard does not filter database, execution or other calls to `error_mail`. Mail failures are logged separately.

## Local verification

Run `prove t/html5_request_guard.t t/html5_request_guard_regeneration.t t/html5_smtp_notifications.t t/rejected_input_upload_http.t` with the local PHP CLI. The policy tests use mock mail and temporary session storage. The regeneration test replaces generated files with stale content in a disposable app and runs the generator again. SMTP and multipart integration tests use local loopback fixtures.
