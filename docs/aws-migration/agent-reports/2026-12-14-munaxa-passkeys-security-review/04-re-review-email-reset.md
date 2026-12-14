# Re-review 04: an emailed password reset removes passkeys (munaxa-identity#81 `6c3e157`)

**Date** 14 Dec 2026 · owner decision 14 Dec 13:33 Amman ("Yes", answer to the open M-1 question):
a password reset through an emailed link also removes all of the person's passkeys. Read-only review;
reviewer does not merge.

**Result: built as decided; 0 Critical, High, Medium or Low. 1 Info.**

## Checked [V]

- After `complete()` succeeds (password set, sessions ended), `PasskeyService.afterPasswordReset`
  removes every passkey on the person's credential home and writes `auth.mfa.removed`
  (`method: passkey`, `reason: password-reset-email`, count). The "password changed" email (EN/AR)
  says the passkeys were removed and to add a new one.
- A setup code's reset token is marked when the code is redeemed (SHA-256 of the token in the cache,
  24 h, longer than any reset token lives), so the lost-phone path keeps working as owner rule 3 says
  and does not remove passkeys. If that mark could not be written, the reset removes the passkeys:
  the safe direction.
- App reset codes (ADR-0014) arrive by email too, are not marked, and so also remove passkeys, as
  intended.
- People covered by a passkey rule still cannot use an emailed reset at all (unchanged), so this
  never takes away the only way a covered person signs in.

## Info

- **I-15** If the removal itself fails (database or cache error), the reset stands, the failure is
  logged as `auth.password_reset.passkeys_not_removed`, and the email does not mention passkeys. An
  operator would see the log; the person still has the "passkey added" notices (M-1 fix). Acceptable.
