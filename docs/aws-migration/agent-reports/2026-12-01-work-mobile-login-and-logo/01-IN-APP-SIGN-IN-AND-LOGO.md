# Munaxa Work app: sign in on the app's own screens, and the real logo

Date: 1 December 2026. Thread "Design and build the Munaxa Work mobile app".

## What the owner asked (1 Dec, 18:13 and 18:14 UTC)

> "Why the mobile app have m. Logo not the munaxa logo? Also when click on sign with munaxa it open a webpage"
>
> "Why not to show the regular mobile app login like other applications"

The coordinator's notes added four things:
- use the proper Munaxa logo, both on the app icon and inside the app;
- build the regular in-app login;
- keep it secure and get a security review;
- ship a new APK.

The School apps should do the same, coordinated through the bus tracking thread.

## Result

| Change | Pull request | Merge |
| --- | --- | --- |
| Identity: in-app sign-in routes (ADR-0012) and the review fixes | munaxa/munaxa-identity#58 | `98c5e57` |
| Work app: native sign-in screens, real logo and the review fixes | munaxa/munaxa-work#91 | `a3a80eb` |

Nothing was deployed. No Testing setting changes: `/api/auth/*` on the Work host already goes to Identity (`infra/aws/stack/services.tf`, rule 50). The native client `work-mobile` and native sign-in were enabled by munaxa-platform#281. The form starts working in Testing once the next start re-pins Identity at `98c5e57` or later, and Work at `a3a80eb` or later.

A new Testing APK is published by `mobile-testing-apk.yml` when #91 merges into main.

## Sign-in, as other apps do it

- **On the app's own screen:** work email and password. When asked, the six-digit two-step code; it submits by itself, and there is a recovery-code option. When the person belongs to more than one company, they pick it from a list.
- **Microsoft or Google** stays a button that opens their page. Their page must be shown; this is what every app does.
- **Still in the browser:** setting up two-step (it needs a QR code), a forced password change, and "Forgot your password?".
- **On the phone:** only the refresh token is kept, in the Android Keystore or iOS Keychain. The password is never stored or logged, and the password field is cleared after a refusal. Autofill and password managers work. Fingerprint or face unlock is unchanged.

### Identity side (ADR-0012)

Identity has three new routes:
- `POST /api/auth/native/password`
- `POST /api/auth/native/organization`
- `POST /api/auth/native/two-step`

They are a second door onto the same sign-in, not a new one. They call `AuthService.login`, `AuthService.chooseOrganisation` and `MfaFlowService.verifyChallenge` exactly as the web form does. So the following all apply unchanged:
- the account lockout, and the address lockout scope;
- the two-step attempt budget and the account-wide two-step lock;
- the generic "email or password do not match" answer, with dummy-hash timing.

The edge limits are shared too:
- `/native/password` counts as a sign-in: per identifier, then per address, in the same budget as the web form.
- `/native/two-step` counts as a second factor: per challenge, then per address.
- `/native/organization` falls under the single sign-on per-address limit.

A two-step challenge or an organisation choice is bound to the client that started it, and is single use. The device session is bound to the client, as after the browser flow.

## The real Munaxa Work logo

The artwork is the brand source in `@munaxa/platform` `assets/work`.
- **App icon:** the legacy launcher icon at every density, plus the Android adaptive icon (white symbol on `#6E1E43`).
- **Inside the app:** the symbol and the "munaxa. work" wordmark on the sign-in screen, the Home header and the lock screen. On the brand band the wordmark is white, as in the platform's "primary on brand" artwork.
- **Screen readers:** the logo is named "Munaxa Work" in Latin letters in every language, Arabic included (owner rule, 1 Dec).

## Independent security review

The review was read-only, of identity#58 and work#91. It found no Critical or High issues, one Medium and three Low.

| Finding | Status |
| --- | --- |
| **M1.** The edge read either spelling of the organisation field, but each route reads only one, so the unused spelling could open a fresh per-identifier budget on both the web and native forms | **Fixed.** Each route's limit counts only the field that route reads (`typedOrganisation`), with tests |
| **L1.** The new routes skip the origin check, so a web page could send simple cross-site form POSTs through visitors' browsers | **Fixed.** JSON only, and `Sec-Fetch-Site: cross-site` is refused. Anything else gets `415 invalid_request` before any limit. Tested |
| **L2.** No per-client switch for the form | **Accepted** and written into ADR-0012. The native client list holds only Munaxa's own apps, and `IDENTITY_NATIVE_SIGN_IN` turns off both the browser flow and the form |
| **L3.** The app did not insist on https | **Fixed.** The app refuses to start with a Work address that is not https. Tested |
| **I1.** Binding to client and user-agent separates apps, but proves nothing (the client id is public) | Documented in the ADR and runbook. The real protection is single use, short lifetime and the attempt budgets |
| **I2.** An edge 429 has `code`, not `error` | **Fixed** in the app: it reads as "wait, then try again" |
| **Log hygiene.** Codes, recovery codes, challenges and choices were not on the redaction list | **Added** as a precaution; nothing logs request bodies today |

Everything else the reviewer checked was confirmed as OK:
- no account enumeration, and two-step cannot be skipped;
- steps cannot be reused, and inputs have size limits;
- responses send `no-store`, and no cookie is read or set;
- on the phone, the password is never kept.

## Checks

- **Identity:** `verify` (typecheck, lint, unit and integration tests, including the new `native-sign-in-form.integration.test.ts` and the edge-limit cases) passed, and so did the image build.
- **Work app:** `flutter analyze` reports no issues and `flutter test` passes 41, with 1 skipped (screenshots).
  - The tests cover the form body going only to Identity, nothing stored but the refresh token, a wrong password, the two-step code wrong then right, no connection, the edge limit, https only, and the whole flow on screen.
  - Screenshots were reviewed for sign-in in English and Arabic, two-step, and very large text on a small phone.

## Along the way

**Image builds.** Images failed on both PRs at first because Alpine 3.24 moved OpenSSL to 3.5.10-r0, which made the 3.5.9-r2 pin uninstallable. munaxa-identity#59 (another thread) moved the pin and retired the D-SSL exception. Identity #58 merged on top of it with green images. I flagged the same failure for the other repositories to the coordinator.

**School apps.** The School bus tracking thread will move the Teacher, Driver, Parent and Student apps to the same routes, with a `school-mobile` client and the School logo. It has been told the final contract: JSON only, the field `organization`, and an edge 429 to be read as "slow down".
