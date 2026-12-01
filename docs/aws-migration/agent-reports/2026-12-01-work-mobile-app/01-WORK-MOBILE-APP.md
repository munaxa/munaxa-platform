# Munaxa Work mobile app (Android now, iPhone later), 1 December 2026

**Owner requests (1 Dec, UTC):** 13:16 "design the mobile app for Munaxa Work and build it, then I test it",
13:26 "first I will test Android", 13:59 "face or fingerprint to log in, enabled from the app's options
after a normal sign-in", 14:01 "act as a professional senior Flutter developer ... produce the ultimate
mobile application".

**Outcome:** one Flutter app for Android and iPhone, built and tested, merged in
[munaxa-work#90](https://github.com/munaxa/munaxa-work/pull/90) (`7280c43`). The Testing settings that
let it sign in are in [munaxa-platform#281](https://github.com/munaxa/munaxa-platform/pull/281)
(this report is in the same PR). Every merge to main that changes the app publishes a Testing APK as a GitHub
pre-release named `work-mobile-testing-1.0.<run>` (workflow `mobile-testing-apk.yml`). **Nothing is deployed:** Testing is down; the app can sign in only after the
next Testing start applies #281 with the Work images re-pinned to a commit that contains work#90.

## What the app does

| Tab | For whom | Work API |
| --- | --- | --- |
| Home | everyone | clock in and out (works offline), today's shift, shortcuts, my requests |
| My attendance | everyone, from Home | `GET /me/attendance`, a week at a time, read only |
| Leave | everyone | balances, ask for leave, cancel a waiting request |
| Pay | everyone | payslips with the API's exact amounts; screenshots blocked (FLAG_SECURE) |
| Team | managers only | approve or decline, who is off soon |
| Me | everyone | profile, language, recovery codes, fingerprint or face sign-in, sign out |

- English and Arabic, right to left in Arabic, Western digits for times and money. "Munaxa" stays in
  Latin letters in Arabic (owner rule, 1 Dec).
- No business logic on the phone: the same `/api/v1` routes and permission checks as the web portals.
- Design: the owner's 30 November Work palette (burgundy band, warm grey page, white cards), Sora/Inter
  for English, IBM Plex Sans Arabic for Arabic. Design artifact shown to the owner before building.

## Sign-in and the phone's security

- **Sign in with Munaxa** (Identity native sign-in, ADR-0004): the system browser opens Identity with
  PKCE S256; Identity returns to the https App Link `https://work.test.munaxa.com/app/signed-in`. The app
  checks the exact address, `state` and `iss` (RFC 9207) before exchanging the code. The password and
  two-step code never pass through the app.
- Access token in memory only. Refresh token in the Android Keystore / iOS Keychain, rotated on every
  use, single-flight, written before use. A sign-out during a refresh revokes the new tokens.
- **Fingerprint or face** (owner request 13:59): off by default; turned on in Me after a normal sign-in;
  biometrics only (no PIN fallback); asked at launch and after five minutes away; "Sign in with my password
  instead" signs the phone out. Same wording and rules as the School app.
- Sign out (or any loss of the session) forgets the cache, unsent punches and the lock setting, then
  revokes at Identity. Backups and device transfer are off. A privacy cover hides the app in the app
  switcher.

## Server changes (munaxa-work#90)

- Attendance: `GET /api/v1/me/attendance` (at most 31 days) and `POST /api/v1/me/attendance/events`
  (`clock_in`/`clock_out` only, source `mobile`, idempotency key namespaced by the caller's employment,
  `capturedOffline` stored). The caller's employment is resolved on the server through a new
  `AttendanceAudiencePort` (Identity link, fail closed). Existing permissions `attendance.read-own` and
  `attendance.event.record-own`. The tenant's existing skew rule decides which time counts.
- Work admin: `/.well-known/assetlinks.json` from `WORK_MOBILE_ANDROID_SHA256` (404 until set) and the
  `/app/signed-in` fallback page; both outside the session middleware.
- CI: `Mobile` job (Flutter 3.50.1) builds the Testing APK and checks its signer; new
  `mobile-testing-apk.yml` publishes the pre-release from main only.

## Testing settings (munaxa-platform#281)

`identity_native_sign_in = "enabled"` with one public client `work-mobile` (only the https App Link),
and `work_mobile_android_sha256` naming the committed Testing signing key. Terraform refuses that public
Testing key outside nonprod, and the Android build refuses the Testing key with any host other than
`work.test.munaxa.com`.

## Independent security review

A separate reviewer read the whole change: **no Critical or High.** Fixed before merge: unsent punches
and the lock cleared on every sign-out; the fallback page uses the configured public host; Testing key
guarded in Gradle and Terraform; the APK workflow split so only the publish job can write, main only;
the temporary OpenAPI workflow ran without stored credentials and was removed; refresh and sign-out can
no longer race; privacy cover in the app switcher. Accepted: the offline tap time is used only within the
tenant's existing skew rule (wording in the app says so). Deferred: the iOS host project (TestFlight
needs an Apple Developer account).

## Quality checks

- Flutter: `flutter analyze` clean; 34 tests (sign-in return checks, PKCE, refresh rotation and
  sign-out, offline punch queue, formats, every screen in English and Arabic, biometric lock, every tab
  and sub-screen at double text size on a small phone, and Android/iPhone accessibility guidelines for
  tap targets, labels and contrast on every tab).
- Attendance `self-service.test.ts` (8 tests), Work admin App Link tests, middleware matcher test.
- Full CI on the merge commit: all five jobs green on the final head `b405e3f` (Product isolation, Mobile, Standards, Lint/Typecheck/Test/Build, Images).

## What the owner does

1. Install the Testing APK from the pre-release link on the Android phone (allow "install unknown
   apps" for the browser once).
2. When Testing is started, the start applies #281 and the re-pinned Work images; then "Sign in with
   Munaxa" works with the Testing account.

## Not yet

iPhone (TestFlight, Apple Developer account, Associated Domains), Hijri dates, switching company inside
the app, push notifications.
