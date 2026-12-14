# Re-review 01: passkey security fixes (munaxa-identity#79 `f63c3d9`)

**Date** 14 Dec 2026 · read-only review of `86b37dd..f63c3d9` (11 files). Reviewer does not merge.

**Result: all five findings fixed; 0 open Critical, High, Medium or Low. 2 new Info.**

| Id | Fix | Verdict |
| -- | --- | ------- |
| M-1 | `passkeyAddedEmail` (EN/AR) sent on every add, web and app (`PasswordRecovery.notifyPasskeyAdded`), with a "This was not me: review my passkeys" link to Identity's Passkeys page. Every part escaped by `render`. Never blocks the add. | Fixed [V]. Removing passkeys at an emailed reset stays an owner question [O]. |
| L-1 | The setup-code window now keeps the SHA-256 of the reset token the code was exchanged for; for a covered person `passwordMaySet` accepts only that token, so an emailed link is refused during the window. ADR now says "for 30 minutes or until a passkey is added". | Fixed [V] |
| L-2 | Removing a passkey ends every other session of the person (this organisation's other sessions, and all sessions in their other memberships); the session that removed it stays. | Fixed [V] |
| L-3 | `originsFor(client)`: browser ceremonies accept Identity's origin and the related web origins only; a native client accepts Identity's origin and only the Android signing keys configured for that client (`IDENTITY_PASSKEY_ANDROID_APPS` optional `|<client id>`; an app with no client id applies to all native clients). | Fixed [V] |
| L-4 | Web registration, removal and the offer page work only when the request's Host is Identity's own host; product hosts get `403 PASSKEY_WRONG_HOST` (JSON) or a redirect to Identity's Passkeys page (dropping the product return address). Passkey sign-in still works on related origins. | Fixed [V] |

New tests (builder): wrong host refused, stale session refused, UV flag false refused, counter going
backwards refused, other sessions ended on remove, setup-code token binding. Builder reports the full
suite 752/752 locally; CI on `f63c3d9` was still running at the time of this re-review.

## New Info

- **I-7** The passkey name in the notice is the one typed when adding it, so whoever adds a passkey
  chooses words that reach the owner's inbox (escaped, at most 100 characters). Low value to an
  attacker, since the email itself is the alarm; could fall back to the provider name.
- **I-8** People who sign in with an employee number and have no email address get no notice; their
  HR sees passkeys only through the person. Same as the existing password-changed notice.
