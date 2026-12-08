# Account deletion page and in-app link (Google Play)

Date: 8 Dec 2026. Asked by Tamer (14:10 UTC, "make them now"), after the Google Play readiness
report (`../2026-12-08-work-app-google-play/`) found no account deletion path.

## Owner question and answer

Tamer (14:07 UTC): an employee can't delete a company account, so how? Answer: Google's rule is about
a path to **ask** for deletion, and accepts a link to a web page instead of a delete inside the app.
The employer stays in control; Munaxa only explains how to ask.

## What was built (merged, live)

- **munaxa/munaxa#276**, squash `73f7f2b`: `https://www.munaxa.com/delete-account` (English plus an
  Arabic section `#arabic`, "Munaxa" in Latin letters). Says the employer or school owns the
  account; ask HR first, or email info@munaxa.com with "Delete my account"; Munaxa confirms with the
  organization; what is deleted (sign-in, notifications, profile, photo, documents, clock-in
  locations) and what the law makes the organization keep (payroll, tax, social security,
  attendance, leave, school records). Footer link and sitemap entry. Deployed by
  "Deploy Cloudflare" (success); page verified live.
- **munaxa/munaxa-work#134**, squash `3d16a43`: Me screen, Security section, row "How to delete my
  account" / "كيف أحذف حسابي" that opens the page in the browser (Arabic readers at `#arabic`), toast
  with the address if the browser can't open. Nothing is deleted in the app. New test
  `delete_account_link_test.dart`; `flutter analyze` clean, `flutter test` all pass, CI green.
  First Testing APK with it: the build after 1.0.19 (1.0.19 was built from an earlier commit).

## For the Play Console

Data safety, "Data deletion": users can request deletion; URL `https://www.munaxa.com/delete-account`.

## Also answered

Closed test (14:15 UTC question): Testing need not run 24/7. Testers must stay opted in for 14 days
and use the app; a fixed daily window is reasonable (Google publishes no usage threshold, so this
is a judgment). Keep Testing on for the hours to a day after each upload, and during the
production review (up to about 7 days), because reviewers sign in at times we don't choose.
