# Addendum 02: passkeys in Munaxa Work (munaxa-work#168 `66c67f3`)

**Date** 14 Dec 2026 · read-only review of [munaxa-work#168](https://github.com/munaxa/munaxa-work/pull/168)
(36 files, +1.5k lines, ADR-0102). Reviewer does not merge.

**Result: 0 Critical, 0 High, 0 Medium, 0 Low, 3 Info.**

## What was checked [V]

- **Settings > Sign-in (admin) and `GET|PUT /api/v1/identity/sign-in-rule`.** The Work API checks
  `identity.membership.manage` and the rule value, then calls Identity **as the signed-in person**
  (`roleCallFor`), so Identity checks again that this person is the product administrator with a
  two-step or freshly confirmed session, and audits the change. Work cannot change the rule on its
  own authority. A refused confirmation becomes a clear "confirm it is you" message. Answers are
  shape-checked (rule from the fixed list, counts non-negative integers).
- **Passkeys links** in the admin, /me and /team menus go to Identity's `/api/auth/passkeys`. On the
  Work host Identity now redirects to its own host (review L-4 fix), so adding and removing happen
  only on Identity's page; the admin link's `returnTo` is dropped by that redirect and is in any case
  limited by Identity's `safeReturnTo`.
- **Android app.** `PasskeyChannel.kt` hands Identity's options JSON to Credential Manager and returns
  the signed JSON unchanged; it keeps and reads no key, logs nothing, and maps failures to fixed
  codes. The sign-in, list, add and remove calls go to Identity's native routes with the app's own
  `client_id` (and its Bearer session for the account routes), so the review fixes apply: the
  challenge is bound to this client, and only this client's configured Android signing keys are
  accepted as the origin. Adding or removing uses "Confirm it is you" when Identity answers
  `confirm_required`. The passkey offer after a password sign-in is a flag in memory only.
- **iPhone app.** No in-app passkeys (no Apple developer account yet); it uses Identity's web page in
  the system browser, which carries all the web checks.

## Info

- **I-9 [O] deploy setting.** For Android passkeys to work, Testing/production must set
  `IDENTITY_PASSKEYS=enabled` and `IDENTITY_PASSKEY_ANDROID_APPS` to the Work app's package and the
  SHA-256 of each signing key in use (debug/Testing key, later the Google Play app signing key),
  bound to the Work app's client id. A wrong key simply refuses the passkey (fails closed).
- **I-10** CI at `66c67f3`: "Standards · Architecture · Localization" failed when this addendum was
  written (not a security matter; the builder fixes it before merge).
- **I-11** People who sign in by employee number and have no email get no "passkey added" notice
  (same as I-8); in the app they see their passkeys on Me > Passkeys.
