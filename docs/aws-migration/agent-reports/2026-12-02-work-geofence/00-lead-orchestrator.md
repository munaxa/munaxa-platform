# Munaxa Work: clock-in checked against work sites (geofence), 2 Dec 2026

**Result:** munaxa-work#101 MERGED as `cd70c93` (ADR-0084). Nothing deployed; Testing stays off
until the owner says start.

## What the owner decided

- **[O] 2 Dec 13:28 UTC, "Block outside the area"** (decision card). Not chosen: allow and flag for
  the manager, warn only.
- **[O] 2 Dec 14:03 UTC, "Keep only the site name"** (decision card, answers review finding M-1).
- Agreed scope: several work sites per company; HR draws each site's circle on Munaxa's own map
  (150 m default, 50 to 5000 m); each employee is held to one site, marked remote (not checked), or
  left on "any active site"; the check runs on the server.

## What was built [V]

- **Server check** in `attendance.record-own-punch` (the Munaxa Work app's own clock-in and
  clock-out), before anything is recorded. While the company has an active site and the person is
  not remote: no location is refused (`location_required`); outside every allowed site is refused
  (`outside_work_site`). Distance is great-circle, plus the phone's own accuracy capped at 50 m.
  Clocks, imports and administrator entries are not checked.
- **What is kept:** a punch that passes keeps only which site it was made at (`work_site_id`), no
  coordinates; the database refuses a row with both. A refused punch keeps nothing. A punch that
  is not checked keeps the rounded location as before.
- **Setup:** new tables `attendance_work_site` and `attendance_site_rule` with row-level security;
  routes `attendance/work-sites` behind the existing `attendance.policy.manage` (HR administrator,
  HR officer). Nobody can set their own rule. Removing a site removes the rules that named it.
- **Admin screen** Attendance, Clock-in areas: draw sites on maps.munaxa.com (MapLibre 6.19.0 and
  PMTiles 4.5.0, the same as School), set who is held where. English and Arabic.
- **App:** says when clock-in is checked, does not send a punch without a location when one is
  needed, shows the refusal reason, and says once if a punch waiting offline was refused.
- Tests: attendance module 129 pass (with Postgres), admin and API suites, CI green on `385f8c9`
  (lint, typecheck, test, build, standards, isolation, images, mobile).

## Security review

Independent review (munaxa-platform#314, `2026-12-02-work-geofence-security-review/`):
0 Critical, 0 High, 1 Medium, 3 Low. L-1 (HR could exempt themselves), L-2 (refused offline punch
not shown) and L-3 (ADR wording on mock location) fixed in `f91f93c`. M-1 (how long coordinates
are kept) resolved by the owner's "keep only the site name" choice, built in `385f8c9`.

## Limits [V]

- A phone's location can be faked (Android mock location); the check stops the ordinary case,
  not a forger. Device attestation was not part of the decision.
- The map could not be screenshotted from the build sandbox (its network blocks maps.munaxa.com).

## Next [O]

When Testing starts: re-pin Work to `cd70c93` or later, run its migrations, and ship a new APK.
