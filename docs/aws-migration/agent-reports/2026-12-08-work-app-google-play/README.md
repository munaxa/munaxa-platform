# Munaxa Work Android app on Google Play: registration, review and readiness

Date: 8 Dec 2026. Asked by Tamer (09:18 UTC): "help me get the Android application onto Google Play;
check their registration and approval steps".
Scope: research plus a read-only check of `munaxa-work` at `597a779` (main). No Play Console
action, no code change, no AWS call.

## Verdict

The app can go on Google Play, but not this week. Three things stand in the way:

1. **A developer account.** Munaxa is not yet a registered company, so an organization account is
   not possible now (it needs a D-U-N-S number, which needs a legal entity). A personal account
   is possible today, but Google then requires a **closed test with at least 12 testers, opted in
   for 14 days in a row**, before it lets the app into production.
2. **Repository gaps** (section 4): a store build (AAB signed with the owner's upload key), an app
   privacy policy, an account deletion page, and the Play signing key in `assetlinks.json`.
3. **A server the store app talks to.** Today the app talks to Testing, which is switched off most
   of the time. A closed test needs Testing (or production) running for the whole 14 days, and a
   public release needs a production Work host.

**Recommendation: open a personal account now** and start the closed test as soon as the
repository gaps are closed. When the Jordan LLC and its D-U-N-S number exist, open an organization
account and **transfer the app** to it; Google keeps users, ratings and reviews in a transfer.
Waiting for the LLC first adds company registration plus up to 30 days for D-U-N-S before the
account even exists.

What changes with a personal account: Google Play shows **Tamer's legal name and country** as the
developer, plus a developer email. That stays until the transfer.

## 1. Account: personal vs organization (official rules)

| | Personal | Organization |
|---|---|---|
| Fee | US$25 one time | US$25 one time |
| Identity | Government ID, legal name and address via a verified Google payments profile | D-U-N-S number, organization name and address, website, phone |
| Shown on Google Play | Developer name, email, legal name and country | Legal name, D-U-N-S, address, email, phone |
| Before production | Closed test, 12+ testers, 14 days continuous, then "Apply for production" (review usually 7 days or less) | No closed test rule |
| Possible for Munaxa today | Yes | No (no legal entity, so no D-U-N-S) |

D-U-N-S is free from Dun & Bradstreet and can take up to 30 days. Avoid paid "D-U-N-S services".

The production application asks about the closed test (how testers were found, did they use all
features, what feedback came in), the app (audience, value, expected first-year installs) and what
changed because of the test. Google may ask for more testing if engagement was low.

## 2. What Google checks before an app is published

| Item | What Google wants | Work app today |
|---|---|---|
| File format | Android App Bundle (`.aab`) for new apps since Aug 2021; Play App Signing turned on by default | Only a Testing APK is built (`mobile-testing-apk.yml`, latest 1.0.18). No AAB job |
| Signing | Upload key (RSA 2048+, kept by Tamer); Google holds the app signing key | Gradle already reads an upload key from `key.properties` or `MUNAXA_ANDROID_*` env vars; no key exists yet |
| Target API | Android 16 (API 36) for new apps and updates since 31 Aug 2026 | `targetSdk = flutter.targetSdkVersion`; Flutter 3.50.1 defaults to 36 (raised in Flutter #168577). Verify on the first AAB |
| App id | Permanent once uploaded | `com.munaxa.work` (good; matches Firebase) |
| Privacy policy URL | Required, must cover the app | munaxa.com/privacy covers **only the website** and says so. No app policy |
| Account deletion | Apps where users get accounts need an in-app path and a web link to request deletion | Neither exists. Work ADR-0038 says erasure is not implemented. See note below |
| Data safety form | Declare every data type collected | Must declare: name, email, employee number, precise location (at punch), photos and files (employee photo, sick notes), salary/pay data, health data (sick notes), device push token |
| Location | Foreground location is fine; **background** location needs a declaration and video | Foreground only (manifest comment: only at punch, while open). No background declaration needed. Keep it that way |
| Notifications | `POST_NOTIFICATIONS` runtime ask | Present (Android 13+) |
| App access for reviewers | Apps behind sign-in must give Google a working test login | Needs a reviewer account on a running server |
| Content rating | IARC questionnaire in Play Console | Not started (business app; expect "Everyone") |
| Target audience | Ages; not for children | Adults (employees) |
| Store listing | Name, short and long description, icon 512x512, feature graphic 1024x500, at least 2 phone screenshots; English and Arabic | Not prepared. "Munaxa" stays in Latin letters in the Arabic listing |

**Account deletion note.** Google's rule covers apps that "let users create an account". In Work,
the employer (HR) creates the login, so the app may be out of scope. Google's page does not say so
directly, and reviewers often reject sign-in apps without a deletion link. The safe answer is a
simple public page (for example `munaxa.com/delete-account`) that says the employer controls the
account, explains how to ask HR, and gives a Munaxa email for requests, with a link to it in the
app's Me screen. That is a small new screen, so it needs Tamer's yes under the owner rule.

## 3. Review times

- Production access application after the closed test: usually 7 days or less.
- Each app review: Google gives no fixed time; new developer accounts often wait several days.
- Realistic total from today: about **4 to 5 weeks** (account verification, repo gaps, 14-day test,
  production review), if Testing or production can run during the test.

## 4. Repository gaps (a thread can prepare these)

1. **Store build job:** a workflow that builds `flutter build appbundle --release` with the upload
   key from GitHub secrets, `-PmunaxaWorkHost=<production host>` and production `--dart-define`s,
   and attaches the `.aab` to a draft release. The Testing APK job stays as it is.
2. **`assetlinks.json` with the Play app signing SHA-256** (Play Console shows it after the first
   upload). Without it, browser sign-in back into the app fails for Play-installed copies.
3. **App privacy policy** page on munaxa.com covering the Work app (data list above, Jordan PDPL,
   retention, employer as controller).
4. **Account deletion page** and an in-app link (needs Tamer's yes, see note).
5. **Store listing text and screenshots**, English and Arabic.
6. **Data safety and content rating answers** written out for Tamer to paste.

## 5. Steps only Tamer can do

1. Create the Play Console account at play.google.com/console with a Google account he will keep
   (for example admin@munaxa.com's Google account): choose **Yourself** (personal), pay US$25,
   verify ID, phone and email. Google may also ask him to verify an Android phone.
2. Create the **upload key** on his own computer (a thread gives the one `keytool` command) and add
   it to GitHub secrets. The key must never be sent in chat or committed.
3. Find **12 or more testers** with Gmail addresses who will keep the app installed and use it for
   14 days (staff, friends, a pilot customer).
4. Keep Testing (or production) running during those 14 days, and approve that cost.
5. Upload the first AAB, fill the forms, press "Apply for production" after day 14.
6. Later: open an organization account after the LLC and D-U-N-S, and request the app transfer.

## 6. Also relevant: Android developer verification

From 30 Sep 2026 Google requires verified developers for installs on certified phones in Indonesia,
Singapore and Thailand, and in all countries in 2027. Today's GitHub APK is not affected in Jordan,
but in 2027 even the sideloaded Testing APK will need a verified developer. A Play Console account
covers this.

## Sources (official, read 8 Dec 2026)

- Testing requirements for new personal accounts: https://support.google.com/googleplay/android-developer/answer/14151465
- Required information to create a developer account: https://support.google.com/googleplay/android-developer/answer/13628312
- Target API level: https://developer.android.com/google/play/requirements/target-sdk
- Play App Signing: https://support.google.com/googleplay/android-developer/answer/9842756
- AAB required for new apps: https://android-developers.googleblog.com/2021/06/the-future-of-android-app-bundles-is.html
- Account deletion: https://support.google.com/googleplay/android-developer/answer/13327111
- Location permissions: https://support.google.com/googleplay/android-developer/answer/9799150
- App transfer: https://support.google.com/googleplay/android-developer/answer/6230247
- Android developer verification: https://support.google.com/android-developer-console/answer/16561738
- Flutter default target SDK 36: https://flutter.googlesource.com/mirrors/flutter/+/4ac6f4d711c452f42d2607bfc59f9ad2b1b67cfa%5E%21/

## Repository evidence (munaxa-work `597a779`)

- `apps/mobile/android/app/build.gradle.kts`: `applicationId = "com.munaxa.work"`, upload key from
  `key.properties` or `MUNAXA_ANDROID_*`, unsigned release otherwise, Testing key only for Testing.
- `apps/mobile/android/app/src/main/AndroidManifest.xml`: INTERNET, USE_BIOMETRIC, FINE and COARSE
  location (foreground only), POST_NOTIFICATIONS; no background location; `allowBackup=false`.
- `.github/workflows/mobile-testing-apk.yml`: APK only, Testing key, pre-release on GitHub.
- `apps/mobile/pubspec.yaml`: `version: 1.0.0+1` (CI sets the build number).
- `munaxa` repo `apps/web/src/app/(hub)/privacy/page.tsx`: website-only policy.
- `docs/adr/0038-personal-data-protection.md` in munaxa-work: "Erasure is not implemented."
