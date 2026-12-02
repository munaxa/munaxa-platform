# Security review: Work app profile, letters, clock-in location, password and devices

- Date: 2 Dec 2026
- Type: independent, read-only security review (no code changed in the reviewed repositories)
- Requested by: the "Enhance Work app with ideas from other HR apps" thread, which fixes findings before merging
- Reviewed:
  - munaxa-work PR #96, branch `claude/project-thread-7lnqyl`, head `ad8a1dd` (commits `2bb1d66`, `dc1d6e6`, `ad8a1dd`)
  - munaxa-identity PR #62, branch `claude/project-thread-7lnqyl`, head `6dfe1cf` (commits `3005f52`, `6dfe1cf`)
- Method: read the PR diffs and the code they call (Identity `AccountSessionsService`, `PasswordChange`,
  edge limits; Work `OwnEmploymentDirectory`, People, Letters and Attendance handlers and views, Flutter
  screens, token store, punch queue; platform `infra/maps` style host check and `bootstrap/maps.tf`).
  Tests were not run here (installs need the GitHub Packages token). At review time work#96 had no
  check runs (GitHub reports merge conflicts with main) and identity#62 checks were still pending.

## Result

**0 Critical, 0 High, 2 Medium, 6 Low**, plus 4 informational notes.

**Re-review (2 Dec, same day): M-1, M-2, L-1, L-3, L-4, L-5 and L-6 are fixed and verified** in
work#96 `e1d22e2` and identity#62 `33542e8`. L-2 and the coordinate-retention part of L-1 are accepted as
follow-up work; I-1 stays as it is. See "Re-review of the fixes" at the end.

No IDOR was found: no new Work route accepts a person, employment or letter id. "Me" is resolved on the
server from the verified membership (`currentMembershipId`) to its primary employment and person, under
two bounded service grants, and every store answer is re-checked against that id. Identity's new routes
check that the bearer token is a live session made for this native client before doing anything.

| ID  | Severity | Area                 | Finding                                                                                     | Status after re-review |
| --- | -------- | -------------------- | ------------------------------------------------------------------------------------------- | ---------------------- |
| M-1 | Medium   | Location privacy     | The attendance day view returns punch coordinates to anyone with `attendance.read`         | Fixed (work `e1d22e2`) |
| M-2 | Medium   | Devices              | "Sign out every other device" and the list cover only the current organisation            | Fixed (identity `33542e8`) |
| L-1 | Low      | Location privacy     | Coordinates stored at full device precision, with no retention period                      | Rounding fixed; retention is follow-up |
| L-2 | Low      | Password change      | No "your password was changed" email after a signed-in change                              | Follow-up (also on web) |
| L-3 | Low      | Mobile / attendance  | Changing the password discards unsent offline punches                                      | Fixed |
| L-4 | Low      | Letters              | No limit on how many letters an employee can ask for                                       | Fixed |
| L-5 | Low      | Mobile               | Home's "last pay" amount can be revealed on a screen without FLAG_SECURE                   | Fixed |
| L-6 | Low      | Mobile / attendance  | A stored punch with missing coordinates becomes (0, 0) and is sent as valid                | Fixed |

## Medium

### M-1 The attendance day view returns punch coordinates to anyone with `attendance.read`

- Where: munaxa-work `packages/modules/attendance/src/application/attendance-queries.ts` (`readDayHandler`,
  permission `attendance.read`, returns `events.map(timeEventView)`), and `attendance-views.ts`
  (`timeEventView` copies `latitude`, `longitude`, `locationAccuracyMetres`).
- The module's own rule says raw events and their device evidence need `attendance.event.read`
  ("Raw events. Its own permission, because these carry device evidence a day view does not"). The day
  view breaks that rule: it returns the same event view with coordinates.
- Before #96 a mobile punch carried no location, so this was latent. With #96 every phone punch can carry
  the person's exact position. In `artifacts/work-roles.json`, `work-payroll-admin` holds
  `work:attendance:read` but not `work:attendance:event:read`, so a payroll administrator can read every
  employee's clock-in coordinates through `GET .../attendance/days/{employmentId}/{date}`. The admin UI does
  not draw them today, but the API returns them.
- Fix: in `readDayHandler`, strip `latitude`, `longitude`, `locationAccuracyMetres` (and `deviceReference`)
  unless the caller also holds `attendance.event.read` (the People module already assembles reads from
  what the caller holds), or use a day-level event view without evidence. Add a test that a caller with
  `attendance.read` only gets no coordinates.

### M-2 "Sign out every other device" and the device list cover only the current organisation

- Where: munaxa-identity `apps/api/src/account/account-sessions.service.ts` (`list` uses
  `listActive(principal.tenantId, principal.userId)`; `revokeOthers` uses
  `revokeOtherSessions(principal.tenantId, principal.userId, ...)`), now reached from the app by
  `GET /api/auth/native/account/sessions` and `POST /api/auth/native/account/sessions/sign-out-others`.
- Under ADR-0010 one person has one password and a membership account in each organisation.
  `PasswordChange` already handles this: it changes the home account and revokes sessions in every
  membership (`homes.memberships`). The device list and "sign out others" do not: sessions the person holds
  in their other organisations (another company, or the same person signed in to Docs or School under
  another organisation) are neither listed nor ended.
- Impact: a person who suspects a stolen session taps "Sign out every other device", is told it worked,
  and an attacker's session in another of their organisations stays live. The same gap exists on the web
  "Your devices" page; the new app screen repeats it and its wording promises "every other device".
- Fix: resolve the credential home and memberships (`CredentialHomes`, as `PasswordChange` does), list
  sessions across all of them (with the organisation name on each row), and revoke across all of them
  except the current session. Until then, change the app wording to "other devices in this company".

## Low

### L-1 Coordinates are stored at full device precision, with no retention period

- Where: work `apps/mobile/lib/src/app/location.dart` (`LocationAccuracy.high`, raw double coordinates,
  `ACCESS_FINE_LOCATION` in the manifest); server stores the values as sent
  (`self-service.use-case.ts` `ownLocation`, `time-event.ts`). No retention or purge exists for event
  coordinates in the attendance module.
- There is no geofence (ADR-0055 says evidence only, never a verdict), so metre-level precision kept
  forever is more than the purpose needs.
- Fix: round on the server (for example 4 decimal places, about 11 m) whatever the phone sends, and set a
  retention period after which coordinates are cleared from time events (the punch stays). Note both in
  the attendance ADR and the privacy notice. Optional: request coarse location only, unless the company
  turns on precise evidence.

### L-2 No "your password was changed" email after a signed-in change

- Where: identity `apps/api/src/password/password-change.ts`; `passwordChangedEmail` is sent only by
  `password-recovery.ts`.
- With two-step now optional for customers, someone holding an unlocked phone and the current password
  can change it from the app and the owner of the account gets no notice. Applies to the web route too.
- Fix: send `passwordChangedEmail` (best effort, after commit) from `PasswordChange` on success, to the
  home account's address, for both web and app.

### L-3 Changing the password discards unsent offline punches

- Where: work `apps/mobile/lib/src/ui/screens/change_password_screen.dart` calls `app.signOut()` after
  success; `AppState.signOut` calls `punches.clear()`.
- A punch tapped offline and not yet sent (with its location) is lost when the person changes the
  password, which is now one tap away in Me. It is an attendance-integrity issue, not a leak.
- Fix: try `punches.flush()` (or the existing send) before the change, refuse the change while punches are
  queued, or keep the queue across a re-sign-in to the same account and organisation.

### L-4 No limit on how many letters an employee can ask for

- Where: work `packages/modules/letters/src/application/self-service.use-case.ts`
  (`requestMyLetterHandler`).
- Any employee can script `POST /api/v1/me/letters/requests` and fill HR's queue. Templates that need no
  approval go straight to the issuing queue.
- Fix: refuse a new request while the same employee has an open request for the same template, and cap
  requests per employee per day (for example 5).

### L-5 Home's "last pay" amount can be revealed on a screen without FLAG_SECURE

- Where: work `apps/mobile/lib/src/ui/screens/home_screen.dart` (`_showPay` reveal of `slip.net`).
  Pay, payslip, profile and password screens set `SecureScreen.set(true)`; Home does not.
- Masked by default, so the risk is small: once revealed, the amount shows in the app switcher and in
  screenshots.
- Fix: set FLAG_SECURE while the amount is revealed, or hide it again when the app goes to the background.

### L-6 A stored punch with missing coordinates becomes (0, 0) and is sent as valid

- Where: work `apps/mobile/lib/src/app/location.dart` `PunchLocation.fromJson` turns a missing or
  non-numeric value into `0`, and `valid` accepts (0, 0).
- Fix: return null from `fromJson` unless both values are numbers, so a damaged queue entry is sent
  without a location rather than with a false one.

## Informational

- I-1 The "is this template offered to employees" check and the request run in two separate
  transactions (`requestMyLetterHandler`). HR unticking a template at that moment could let one request
  through. Check `employeeRequestable` inside the same transaction as the insert, or accept it.
- I-2 `POST /api/auth/native/account/password` is not in an edge rate-limit rule (it is JSON-only and
  refuses cross-site by `NATIVE_ACCOUNT_PREFIX`). `PasswordChange` has its own fail-closed limit of 5 per
  account per 15 minutes, which is enough. Adding it to `MFA_ROUTES` would add a per-session count.
- I-3 Sign-out-others needs no password or code. This matches the web and is the right choice (a person
  who suspects a device must be able to act fast).
- I-4 work#96 has merge conflicts with main and no CI ran on its head at review time; identity#62 checks
  were pending. Rebase and green CI are needed before merge.

## What was checked and is sound

- **Tenant scoping and IDOR (Work).** `GET /api/v1/me/profile`, `GET /api/v1/me/letters` and
  `POST /api/v1/me/letters/requests` take no ids. `OwnEmploymentDirectory` uses only
  `currentMembershipId()` and two bounded grants (`identity.employment-link.read`,
  `employment.employment.read`); any failure means "nobody". Handlers re-check person and employment ids
  on every row. Letters list only the caller's employment's requests and show no approval chain, salary,
  substituted values or verification token. Only `employeeRequestable`, active, published templates can
  be asked for, and the request goes through the normal path, so approval rules and `letter.include-salary`
  at issue still apply.
- **Profile data.** No national identifiers, sensitive fields, tags, notes, internal ids or versions; only
  rows in force today. `people.read-own` is granted only to `work-employee` (plus HR roles that already
  read the register).
- **Identity account routes.** Every route checks client id, a well-formed bearer token, a live session
  and that the session was made for this native client (`sessionHeldBy`), before the services resolve the
  token again. No cookie, JSON only, cross-site refused, `no-store`. The device list is the allow-listed
  view without the IP prefix: id, current, coarse device name, two timestamps.
- **Password change.** Current password required; step-up with a code when two-step is on; policy,
  breach and reuse checks; 5 tries per account per 15 minutes, failing closed; one transaction that
  changes the home account, revokes reset links and all sessions and refresh tokens, then all other
  memberships' sessions; audited. The app clears the fields, signs out after success and keeps the screen
  out of screenshots.
- **Location.** Read only at a punch or while Home is open, never in the background; refusing never blocks
  a punch; the employee's own reads never return coordinates; the server keeps only three validated
  fields. Maps load only from `maps.munaxa.com` (platform `infra/maps` test refuses any other style host;
  no geocoder; place names come from map labels) and the maps CloudFront distribution has no access log
  (`bootstrap.tftest.hcl` asserts it), so tile requests do not build a location history.
- **Mobile token storage.** Refresh token and organisation in `flutter_secure_storage` (Android Keystore,
  iOS first-unlock-this-device); access token in memory only; sign-out clears the screen cache, the
  queue and the store.

## Suggested order for the fixing thread

1. M-1 (day view evidence) and L-1 (rounding, retention): both before the clock card reaches Testing.
2. M-2: either the cross-organisation fix or the wording change before merge; the full fix can follow.
3. L-2 to L-6 in the same PRs if small, else a follow-up.

## Re-review of the fixes

Checked on 2 Dec at munaxa-work `e1d22e2` (after a merge of main, `9bf7187`) and munaxa-identity
`33542e8`. Read-only: the fixes were written by the Work app thread. CI on both heads was still running
when this was written.

| ID  | Verdict | What I checked |
| --- | ------- | -------------- |
| M-1 | Fixed | `readDayHandler` asks `permissions.holds(attendance.event.read)` and otherwise maps each event through `withoutEvidence`, which removes `latitude`, `longitude`, `locationAccuracyMetres` and `deviceReference`. With no checker wired, evidence is withheld (fails closed). The real checker is passed from `identity.module.ts` into `attendanceModuleFor`. A new test in `self-service.test.ts` reads the same day as a payroll-like caller (no coordinates, no accuracy) and as a caller with `attendance.event.read` (coordinates present). |
| M-2 | Fixed | `AccountSessionsService.list` now adds the active sessions of every other membership from `security.homes.memberships` (each filtered to its own account), and `revokeOthers` calls `revokeAllForUser` on each other membership and audits each. A failure to read memberships answers "none" for the others but never fails the caller's own list or sign-out. New test in `organisation-accounts.http.integration.test.ts`. |
| L-1 | Rounding fixed; retention follow-up | `ownLocation` rounds latitude and longitude to 4 decimal places on the server before storing; non-finite values pass through so the domain check refuses them. Test updated to send 6-decimal values. No retention period yet. |
| L-2 | Accepted as follow-up | No change; applies to web and app alike. |
| L-3 | Fixed | The change-password screen flushes waiting punches first and refuses the change, with a clear message in English and Arabic, while any remain. |
| L-4 | Fixed | In the same transaction as the "offered" check, a request is refused when the same template is already open (`requested` to `generated`) or when 5 requests were made in the last 24 hours. Test covers both. |
| L-5 | Fixed | Home sets FLAG_SECURE while the pay amount is revealed and clears it on hide and on dispose. |
| L-6 | Fixed | `PunchLocation.fromJson` returns null unless both values are finite numbers on the globe; the queue keeps that null. |
| I-1 | Partly addressed | The offered and limit checks now share one transaction, but the insert still runs in the request handler's own transaction. Two requests sent at the same moment could both pass the limit. Acceptable. |

New informational notes from the re-review:

- I-5 The combined device list now shows sessions from other organisations, but the per-row "sign out
  this device" (`revoke`) is still scoped to the caller's own organisation, so on such a row it answers
  not-found. The app has no per-row sign-out, so this affects only the web page. Either scope `revoke`
  to the memberships too, or hide the button on those rows. Showing the organisation name on each row
  would also help the person recognise them.
- I-6 Follow-up list for the owner: a password-changed email after a signed-in change (L-2), and a
  retention period for punch coordinates (L-1).

**Re-review result: no open Critical, High or Medium findings.** Merge still needs green CI on both
heads.

