# Independent security review: optional two-step, company sign-in and app password reset

Reviewer: separate agent, read-only, given the code and not the author's conclusions.

## munaxa-identity #61 and munaxa-work #93

0 Critical, 0 High.

| ID | Finding | Result |
| --- | --- | --- |
| M1 | Reset-code redemption answered an unknown address differently from a wrong code, and did not lock after 5 tries in that case, so the answers told whether an address had an account. | Fixed: one path for both, `locked` after 5 tries either way; test added. |
| L1 | Earlier reset tokens are not revoked when a new code is delivered. | Accepted: Platform's reset request already revokes earlier tokens. |
| L2 | Code delivery had only a per-address budget; spellings of one account's address could each get one. | Fixed: per-account budget for code delivery. |
| L3 | The `sso_returned` loop guard could be bypassed by repeating the parameter. | Fixed: the parameter is removed before it is added once, and any form of it counts; test added. |
| L4 | Work app showed the authenticator secret and recovery codes in screenshots, and the copy stayed in the clipboard. | Fixed: the two-step screen blocks screenshots while open and clears copied text after 60 seconds. |

## munaxa-school #52 and munaxa-docs #200

0 Critical, 0 High, 0 Medium. Checked and sound: platform-staff second factor still enforced on
linking and every sign-in; `login_hint` validated (no whitespace, `& # < > "`, max 200) and `lang`
only `ar`/`en`, both URL-encoded, fixed issuer and redirect; Docs has only customer roles.

| ID | Finding | Result |
| --- | --- | --- |
| L1 | Two-step screen: an Identity session made while the screen closes, or replaced by a new sign-in, was not revoked. | Fixed: revoked in both cases, and when the status check fails. |
| L2 | Two-step and forgot-password screens could be screenshotted unless the app lock was on. | Fixed: both screens block screenshots while open and restore the app-lock setting after. |
| L3 | Copied secret and recovery codes are plain clipboard text (wiped after 60 seconds while the app runs). | Accepted, same as Work; the `otpauth` button is the main path. |
| L4 | The School API request log wrote the typed work email (`login_hint`). | Fixed: redacted in the log line; test added. |

Info notes: the reset token stays in memory only until the screen closes and is single-use; Docs
must bring the second-factor check back if it ever gets a Munaxa-staff role.
