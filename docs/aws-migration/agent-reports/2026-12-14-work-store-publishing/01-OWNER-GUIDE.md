# What Tamer does when each store account opens

Everything else is ready in the code. Your part is the accounts, a few clicks, and the store forms.
Where a step is technical (making keys), Claude does it with you on your computer, so no key is
ever pasted into a chat.

## Before either store

- Testing must be **on** while a store is reviewing the app, and during Google's 14-day closed test.
  Reviewers sign in with a demo account in Testing. If Testing is off, the review fails.
- The privacy policy page is live: `www.munaxa.com/privacy/work-app` (English and Arabic).

## Google Play

1. **Open the account:** play.google.com/console, personal account, US$25, your ID. (Move the app
   to a company account later, after the LLC and a D-U-N-S number; users and reviews move with it.)
2. **Create the app:** "Create app", name **Munaxa Work**, default language English (United
   States), App, Free.
3. **Make the upload key** (Claude with you, one time): a key file that only you keep, plus a backup
   copy somewhere safe. Claude saves it as GitHub secrets in the `store-publishing` environment.
   If this key is lost, Google can reset it; the app itself is not lost.
4. **Let the robot upload** (Claude with you, one time): a Google Cloud "service account", invited
   in Play Console > Users and permissions with release rights. Claude saves its key as the secret
   `GOOGLE_PLAY_JSON_KEY`.
5. **First upload by hand** (Google requires it once): run GitHub **Actions > Mobile store release**
   with `google-play` and `build`, download the `.aab` from the run, and upload it in Play Console >
   Testing > Internal testing. Accept "Play App Signing".
6. **Fill the forms** with the answers in [02-STORE-RULES-CHECK.md](02-STORE-RULES-CHECK.md):
   Privacy policy, App access (demo account), Ads, Content rating, Target audience, Data safety,
   Government, Financial features, Health.
7. **Store listing:** run the workflow with `google-play` and `listing`. Text, icon, feature graphic
   and pictures in English and Arabic are uploaded for you.
8. **Closed test, 14 days:** add at least 12 testers (their Gmail addresses) to Closed testing, run
   the workflow with `build-and-upload` and track `alpha`, then press **Start rollout** in Play
   Console. Testers must stay opted in and use the app for 14 days in a row.
9. **Production:** after the 14 days, "Apply for production" in Play Console (Google answers in
   about 7 days).

Every later version: run the workflow with `build-and-upload`, then press **Start rollout**.

## App Store (iPhone and iPad)

1. **Open the account:** developer.apple.com/programs, US$99 a year. As a person now (your name
   shows as the seller), or as the company after the LLC and a D-U-N-S number.
2. **Register the app ID:** Certificates, Identifiers & Profiles > Identifiers > `+` > App IDs >
   bundle ID `com.munaxa.work`, description "Munaxa Work".
3. **Create the app:** App Store Connect > Apps > `+` > New App: iOS, name **Munaxa Work**, primary
   language English (U.S.), bundle ID `com.munaxa.work`, SKU `munaxa-work`.
4. **API key** (Claude with you): App Store Connect > Users and Access > Integrations > App Store
   Connect API > Team key with "App Manager". Claude saves the Key ID, Issuer ID and the `.p8`
   file as secrets, and your Team ID as a variable.
5. **Distribution certificate** (Claude with you, one time, works on Windows): Claude makes the
   certificate request and the `.p12`, you upload the request in Certificates > `+` > Apple
   Distribution, and Claude saves the result as secrets.
6. **Demo account for Apple:** Claude saves the Testing demo login as `APP_REVIEW_DEMO_USER` and
   `APP_REVIEW_DEMO_PASSWORD` (a test account with two-step off). Add your contact name, phone and
   email in App Store Connect > the version > App Review Information.
7. **Fill the forms** with [02-STORE-RULES-CHECK.md](02-STORE-RULES-CHECK.md): App Privacy, Age
   Rating, Pricing (Free), category Business.
8. **Build and listing:** run the workflow with `app-store` and `build-and-upload` (it reaches
   TestFlight), then `app-store` and `listing` (text and pictures).
9. **Try it in TestFlight** on your iPhone, then press **Submit for Review** in App Store Connect.

Later, once the account exists: iPhone notifications (an Apple push key added to Firebase) and
company sign-in on iPhone (Associated Domains). Each is a small follow-up.

## The workflow, in one line

GitHub > munaxa-work > **Actions > Mobile store release > Run workflow**, choose the store, the step
(`build`, `build-and-upload` or `listing`) and `testing`. If you add yourself as a required
reviewer of the `store-publishing` environment, each run also waits for your **Approve**.
