# Work app store publishing with Fastlane, and the store rules check

**Date:** 14 Dec 2026 · **Thread:** "Automate Work app store publishing" · **Requested by:** Tamer

## Owner asks

1. 06:14 UTC "Yes": set up Fastlane (build, sign, upload to Google Play and the App Store, store
   text in English and Arabic, release notes) and automatic store screenshots of the main screens
   in English and Arabic at each store's sizes. Nothing changes in Testing.
2. 06:15 UTC "Yea": add a check of the Work app against Google Play and App Store rules, fix what
   the repository can fix, and give a short list of answers for the store forms.

## Result

| Item | Where | State |
| ---- | ----- | ----- |
| Fastlane lanes, store text EN/AR, store pictures, release and check workflows, store rules fixes in the app | [munaxa-work#162](https://github.com/munaxa/munaxa-work/pull/162) | **[V]** MERGED `d64c346`, all checks green. Not deployed (the next Testing APK and iPhone build carry the app changes) |
| App privacy policy page `www.munaxa.com/privacy/work-app` (EN + Arabic) | [munaxa#277](https://github.com/munaxa/munaxa/pull/277) | **[V]** MERGED `8a79a20` after Tamer picked "Publish it now" (06:46 UTC); Deploy Cloudflare succeeded and the page is live with its Arabic section |
| What Tamer does when each store account opens | [01-OWNER-GUIDE.md](01-OWNER-GUIDE.md) | Ready |
| Store rules check and the answers for the store forms | [02-STORE-RULES-CHECK.md](02-STORE-RULES-CHECK.md) | Ready |

**[V]** Nothing was uploaded, no secret was created or read, nothing changed in AWS or Testing.

## What was built (munaxa-work#162, ADR-0101)

- **Fastlane** in `apps/mobile/fastlane`, pinned by `Gemfile.lock` (fastlane 2.243.0). One lane per
  step: `screenshots`, `android build|upload|listing`, `ios build|upload|listing`.
  - Play uploads are always **drafts** on internal, closed (alpha) or open (beta) testing; Tamer
    presses "Start rollout" in Play Console. Production is not a lane.
  - App Store uploads stop at **TestFlight**; the listing lane never submits for review.
  - The Android build stops unless the bundle has exactly one signer and it is not the public
    Testing key.
- **Store text** in English and Arabic for both stores, "Munaxa" in Latin letters, checked by
  `tooling/mobile/check-store-listing.mjs` (present, within store limits, links on www.munaxa.com).
  The iPhone description leaves out notifications, because iPhone push is still off.
- **Store pictures** rendered from the real screens with a made-up company: Home with the clock-in
  card, Leave, New request, payslip, attendance; English and Arabic; Play phone 1080 x 1920 and
  feature graphic 1024 x 500, iPhone 6.9" 1320 x 2868, iPhone 6.3" 1206 x 2622, iPad 13"
  2064 x 2752. 40 pictures in about 40 seconds, RGB without alpha (Apple refuses alpha). Made fresh
  for every release, not kept in git. Play icon 512 x 512 committed.
- **Workflows:** `mobile-store-release.yml` (by hand, main only, keys from the `store-publishing`
  environment) and `mobile-store-check.yml` (every app PR, no secret: text check, pictures, and a
  Fastlane Android build signed by a throwaway key, so the lanes keep working before the accounts
  exist).
- **Store rules fixes in the app:** "Privacy policy" on Me (beside "How to delete my account"); the
  iPhone privacy manifest `PrivacyInfo.xcprivacy`; "Sign in with Microsoft or Google" hidden on
  iPhone until Universal Links are set up (today it would leave an App Reviewer stuck in Safari).
  Android is unchanged.

## Checks

- **[V]** `flutter analyze`: no issues. `flutter test`: 130 passed, 2 picture-only tags skipped.
- **[V]** `bundle exec fastlane screenshots`: 40 pictures + feature graphic at the exact sizes, RGB.
- **[V]** Build lanes stop with a message naming the missing key; `fastlane lanes` lists all 7.
- **[V]** Standards, CODEOWNERS, localization, architecture and the store text check pass.
- **[V]** Website PR: lint, typecheck, test, build and security scans green.
- **[V]** munaxa-work#162 CI all green, including the new store check (pictures + a Fastlane `.aab`
  signed by a throwaway key on GitHub's runner) and the iPhone build with the privacy manifest.

## Not done, on purpose

- No upload, no store account, no key: they need Tamer's accounts (01-OWNER-GUIDE.md).
- Self-service account deletion inside the app was not built: it would be a new feature. It is the
  one App Store risk to decide if Apple asks (02-STORE-RULES-CHECK.md, item A1).
