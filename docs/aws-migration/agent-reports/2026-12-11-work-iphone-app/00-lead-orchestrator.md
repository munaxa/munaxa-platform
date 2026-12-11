# Work app on iPhone without an Apple Developer account

**Date** 11 Dec 2026 · **Thread** "Test the Work app on iPhone" · **Asked by** Tamer
("Can we test work app in iphone? Before I subscribe on iOS developer", "Windows pc", "Make the
iphone app as android one we did").

## Result

- **[V]** munaxa-work#153 MERGED `9c78118` (ADR-0099): the iPhone (iOS) host project for the Flutter
  Work app, bundle ID `com.munaxa.work` (same as Android), Munaxa Work brand icon, English and
  Arabic permission texts ("Munaxa" in Latin letters), minimum iOS 15.5 (the map library needs it).
- **[V]** New workflow `mobile-testing-iphone.yml`: builds an **unsigned** `.ipa` on a GitHub macOS
  runner (Xcode 26.3, Flutter 3.50.1) and, on every main change to `apps/mobile`, publishes a
  pre-release `work-mobile-iphone-testing-1.0.<run>` on
  https://github.com/munaxa/munaxa-work/releases, beside the Android APK. Pull requests only build.
  PR build run: `Built build/ios/iphoneos/Runner.app (36.9MB)`, bundle ID, name, 4 permission texts
  and Arabic texts checked in CI.
- **[V]** Standards gate: Xcode naming rule for `apps/mobile/ios/` (like ADR-0031 for Android).
- Owner guide for Windows + Sideloadly: [01-WINDOWS-INSTALL-GUIDE.md](01-WINDOWS-INSTALL-GUIDE.md).

## Same as Android

Same Dart code and screens: sign-in on the app's own screen (email or employee number, two-step,
forgotten password), clock in on Munaxa's map with location while open, leave, claims, pay, team
approvals, Face ID lock, documents from camera or photos, Arabic/English, Keychain refresh token
(`first_unlock_this_device`). Pay screen privacy: Android blocks screenshots (FLAG_SECURE); on
iPhone the same channel covers the app in the brand colour in the app switcher and during screen
recording. **[V]** iOS does not let an app block a still screenshot.

## Not on iPhone until the paid Apple Developer account **[O]**

- Push notifications: need an Apple push key (APNs) in Firebase and the `aps-environment`
  entitlement; a free Apple ID cannot sign it. The iPhone build passes no Firebase settings, so push
  is off and nothing breaks.
- "Sign in with Microsoft or Google": the return link needs Associated Domains and an
  `apple-app-site-association` file with the Apple Team ID.
- TestFlight / App Store.

## Free Apple ID limits (Sideloadly FAQ) **[V]**

App works 7 days then must be reinstalled; up to 3 sideloaded apps; 10 new App IDs per 7 days;
Developer Mode on iOS 16+; trust the Apple ID under VPN & Device Management; iTunes and iCloud must be
the web versions, not the Microsoft Store ones. Source: https://sideloadly.io/faq

## Testing (server side)

- **[V]** No Testing or Identity change is needed. Identity's native sign-in routes are JSON and
  use the user-agent only to name the session ("iPhone"); `work-mobile` is already a listed client.
- **[O]** Testing is OFF (owner rule). To sign in from the iPhone, start Testing as usual; nothing
  extra to apply. Nothing was deployed or changed in AWS by this thread.

## Notes

- arm64 macOS runners were at capacity on 11 Dec (jobs cancelled unpicked); the workflow uses
  `macos-15-intel` with its newest Xcode 26 (firebase-ios-sdk 13 needs Swift tools 6.2).
- Repos are public, so macOS minutes are free.
