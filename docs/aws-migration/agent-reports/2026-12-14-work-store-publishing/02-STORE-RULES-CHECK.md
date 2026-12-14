# Munaxa Work app against Google Play and App Store rules

Checked 14 Dec 2026 against munaxa-work `203bc5a` plus munaxa-work#162. Labels: **[V]** verified in
the code or the store's own page, **[R]** recommended, **[O]** owner action.

## Result

No blocker left in the repository. Two owner items decide whether a review passes: **Testing must
be on during every review and the 14-day Play closed test**, and the **App Review demo account**.
One judgement risk remains on Apple's account deletion rule (A1).

## Fixed in this work

| # | Rule | What was wrong | Fix |
| - | ---- | -------------- | --- |
| F1 | Both stores: privacy policy describing the app | munaxa.com/privacy covers only the website | `www.munaxa.com/privacy/work-app`, EN + AR (munaxa#277); in both listings |
| F2 | Apple 5.1.1(i): privacy policy reachable in the app | No link in the app | Me > Security > "Privacy policy" (munaxa-work#162) |
| F3 | Apple privacy manifest | None for the app | `ios/Runner/PrivacyInfo.xcprivacy`: no tracking, UserDefaults reason CA92.1, the data the app sends |
| F4 | Apple 2.1 (app completeness) | "Sign in with Microsoft or Google" on iPhone leaves the person in Safari (no Universal Links yet) | Hidden on iPhone until Associated Domains exist; Android unchanged |
| F5 | Apple 2.3 (accurate metadata) | iPhone has no notifications yet | iPhone description leaves notifications out |
| F6 | Play: app bundle (.aab), upload key | No store build | `fastlane android build`, upload key from secrets, Testing key refused |
| F7 | Apple: pictures without alpha, iPad pictures because the app runs on iPad | None | RGB pictures for iPhone 6.9", 6.3" and iPad 13" |

## Already in place (verified)

| Rule | State |
| ---- | ----- |
| Play target API 36 (required for new apps and updates since 31 Aug 2026) | **[V]** Flutter 3.50.1 targets 36; Google raises it each August (37 expected Aug 2027) |
| Play account deletion web page + in-app path | **[V]** www.munaxa.com/delete-account and Me > "How to delete my account" (munaxa#276, work#134) |
| Location only in the foreground, with a reason | **[V]** No background location permission; iPhone text "only while the app is open"; Home says "Your location is saved with each clock-in and clock-out" before the tap |
| Photos | **[V]** System picker and camera; no READ_MEDIA_* or storage permission, so Play's photo permission form does not apply |
| Notifications | **[V]** POST_NOTIFICATIONS asked after sign-in |
| Apple 4.8 (Sign in with Apple) | **[V]** Not required: business app that signs in only with accounts the employer creates |
| Apple export compliance | **[V]** `ITSAppUsesNonExemptEncryption = false` (only standard HTTPS) |
| No ads, analytics, tracking SDKs, foreground services, exact alarms, accessibility services, all-apps query | **[V]** Checked the app and every plugin's Android manifest |
| Payslip screen protection | **[V]** Android FLAG_SECURE; iPhone covered in the app switcher and while recording |

## Risks to know

- **A1. Apple 5.1.1(v), account deletion. [R]** Apple requires apps "that support account creation"
  to let people start deletion in the app, and says email or support flows are not enough outside
  regulated industries. Munaxa Work has no sign-up (the employer creates accounts), and the app
  links to the delete-account page, so it should pass; the App Review notes say so. If Apple still
  objects, the fix is a new feature (an in-app "Ask to delete my account" that sends the request to
  HR), which needs Tamer's yes first.
- **A2. Apple 2.1 and Play App access. [O]** Reviewers must sign in. Keep Testing on for the whole
  review (often 1 to 3 days, sometimes longer) and give a demo account with two-step off.
- **A3. Play closed test. [O]** 12 testers opted in for 14 days in a row, using the app, so
  Testing needs to be on during their use each day.
- **A4. Apple seller name. [O]** A personal Apple account shows Tamer's own name as the seller;
  a company account needs the LLC and a D-U-N-S number.
- **A5. Company sign-in on Android from Play.** Play re-signs the app with Google's key, so the
  sign-in return link needs that key's SHA-256 in Testing's `WORK_MOBILE_ANDROID_SHA256`. Only
  matters once a company uses Microsoft or Google sign-in (none today).

## Answers for the store forms

### Google Play Console (App content)

| Form | Answer |
| ---- | ------ |
| Privacy policy | `https://www.munaxa.com/privacy/work-app` |
| App access | "All or some functionality is restricted": add the Testing demo email and password; note "Business app; accounts are created by the employer. Two-step is off for this account." |
| Ads | No ads |
| Content rating (IARC) | Category "All other app types"; every question No (no violence, sexual content, language, drugs, gambling, user-to-user chat, location shared with other users, digital purchases). Expected: Everyone / 3+ |
| Target audience | 18 and over only. Not designed for children |
| News app | No |
| Government app | No |
| Financial features | "My app doesn't provide any financial features" (it shows payslips, it moves no money) |
| Health apps | "My app doesn't have any health features" (a sick note upload is an HR document) |
| Data safety: collects or shares? | Collects: Yes. Shares with third parties: No (AWS and Firebase are service providers, which is not "sharing") |
| Data safety: security | Encrypted in transit: Yes. People can ask for deletion: Yes, `https://www.munaxa.com/delete-account` |
| Data types (all: Collected, not shared, purpose App functionality; plus Account management where noted) | Location: Precise location (required, at clock-in only) · Personal info: Email address, User IDs (account management) · Health and fitness: Health info (sick notes added by the person, optional) · Photos and videos: Photos (optional) · Files and docs (optional) · App activity: Other user-generated content (request text) · Device or other IDs (notification token) |
| Not collected | Name, phone, address, financial info, contacts, messages, calendar, web history, app interactions, crash logs, diagnostics |

### App Store Connect

| Form | Answer |
| ---- | ------ |
| App Privacy: tracking | "No, we do not use data for tracking" |
| App Privacy: data types (each: Linked to the user, Not used for tracking, purpose App Functionality) | Location: Precise Location · Contact Info: Email Address · Identifiers: User ID · User Content: Photos or Videos, Other User Content · Health and Fitness: Health. Add Identifiers: Device ID when iPhone notifications are turned on |
| Privacy Policy URL | `https://www.munaxa.com/privacy/work-app` (Fastlane fills it) |
| Age rating | Every question None or No; no unrestricted web access (links open Safari). Expected 4+ |
| Category | Business, secondary Productivity (Fastlane fills it) |
| Price | Free |
| App Review Information | Sign-in required: the demo email and password (Fastlane fills them from secrets). Notes are filled by Fastlane. Contact name, phone, email: Tamer |
| Export compliance | Already answered in the app: standard encryption only |

## Sources

- [Google Play target API level](https://developer.android.com/google/play/requirements/target-sdk)
- [App Store screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
- [App Review 5.1.1(v) account deletion](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion)
- [Offering account deletion in your app](https://developer.apple.com/support/offering-account-deletion-in-your-app)
- Project report 2026-12-08-work-app-google-play (Play personal account rules, 12 testers / 14 days)
