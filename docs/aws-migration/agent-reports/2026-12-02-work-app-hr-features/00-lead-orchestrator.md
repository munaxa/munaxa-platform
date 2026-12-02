# Work app: HR features from a reference app (P1, items 1 to 6)

Date: 2 Dec 2026. Thread: "Enhance Work app with ideas from other HR apps".

## What the owner asked

Tamer sent eight screenshots of a third-party HR mobile app and asked to explore its **features**
(not its look) to improve the Munaxa Work app. Rules kept throughout: no layout, art, colours,
names or branding copied; maps come from Munaxa's own map (maps.munaxa.com); English and Arabic;
"Munaxa" never translated.

A gap list was made (P1, P2, P3). On 2 Dec the owner picked **P1, items 1 to 6** on a decision card.

## What was built

| #   | Feature                                    | Where                                                                                                                                                                                                                                                       |
| --- | ------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | Home cards: each leave balance + last pay  | App home strip. Last pay hidden until the eye is tapped; the screen is then kept out of screenshots.                                                                                                                                                        |
| 2   | Recent requests with status                | Home card + "My requests" screen: leave and letters on one timeline.                                                                                                                                                                                        |
| 3   | Clock card on a Munaxa map                 | Live clock, map from maps.munaxa.com (MapLibre, not interactive), place name read from the map's own labels (no geocoder, no outside service). A punch carries the phone's position when the person allows it; a person who says no still clocks in.        |
| 4   | My profile                                 | `GET /me/profile` (new permission `people.read-own`, employee role holds it). Read-only, screen kept out of screenshots.                                                                                                                                    |
| 5   | Ask for a letter and follow it             | `POST/GET /me/letters`: type, language, purpose, addressee. One open request per type, at most 5 a day.                                                                                                                                                     |
| 6   | Where I am signed in + change password     | Identity native routes: list my sessions (all my organisations), sign out other devices, change password (code first when two-step is on). Waiting punches are sent before the change, because the change signs this phone out.                           |

## Pull requests

- **munaxa-work#96** (MERGED `ee97034`): server (people, letters, attendance evidence) and the Flutter app. 61 Flutter
  tests, new `hr_features_test.dart` (16 tests), API tests for every new route. 14 design
  screenshots in English and Arabic.
- **munaxa-identity#62** (MERGED `0d0c0d5`): native account routes `account/sessions`, sign-out-others,
  `account/password`.

Both also carry the BusyBox 1.37.0-r32 pin for the new HIGH CVE-2026-140044 (main had it already
by merge time, so the merges keep main's version).

Two build changes came with it: the Android release build now uses Java 21 (MapLibre's Android
library needs it; the app still targets Java 17), and the OpenAPI check prints a diff when the
committed file is out of date.

## Security review

Independent review in its own thread, report
[2026-12-02-work-profile-account-security-review](../2026-12-02-work-profile-account-security-review/)
(platform#297): **0 Critical, 0 High, 2 Medium, 6 Low.**

| Finding | Fix |
| ------- | --- |
| M-1 a day's attendance read showed punch locations to anyone who could read the day | Evidence is stripped unless the caller holds `attendance.event.read`; test added. |
| M-2 session list and sign-out-others missed the person's other organisations (ADR-0010) | Both cover every membership; integration test added. |
| L-1 coordinates more precise than needed | Rounded to 4 decimals (about 11 m) on the server. |
| L-3 changing the password dropped unsent offline punches | The screen sends waiting punches first and refuses the change while any remain. |
| L-4 no limit on letter requests | One open request per letter type, at most 5 in 24 hours, checked in the same transaction as the "offered" check. |
| L-5 last pay could be revealed on a screen that allows screenshots | The screen is kept out of screenshots while the amount is shown. |
| L-6 a stored punch with missing coordinates became (0, 0) | Damaged queued locations are dropped, never sent. |
| I-5 revoking one session of another organisation | Revoke tries every membership; audit uses the matching tenant. |

The reviewer re-checked the fixes: nothing at Medium or above is open.

**Left as follow-ups [R]:**

- L-2: no email after a password change made while signed in (same as the web today).
- How long punch coordinates are kept (a retention period should be set before real customers).
- I-1: the letter limit check and the insert run in separate transactions, so two requests sent
  at the same instant could both pass the limit (reviewer: acceptable).

## Not done (deploy) [O]

Nothing is deployed. To see this in Testing:

1. Re-pin Identity and Work in Testing to the merge commits (next combined Testing update).
2. Re-run `seed-work-roles` so employees hold `work:people:read-own`.
3. Install the new Testing APK (published from main automatically).

## Still open from the gap list

P2: geofence (needs an ADR), push notifications, change-of-details requests, company documents.
P3: loans, provident fund, chatbot.
