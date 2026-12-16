# My attendance: Late, Left early and Missing punch marks (16 Dec 2026)

Thread "Mark late and early leave in my attendance". Repo munaxa-work, PR [#175](https://github.com/munaxa/munaxa-work/pull/175), **MERGED d7394be** (16 Dec 2026 ~07:50 UTC), all checks green.

## Owner's ask

- 16 Dec 06:56 UTC: "In my attendance when employee late on punch or leave early, mark his attendance with late, early leave, consider the 10+- or what the hr manager set for calculation"
- 16 Dec 07:01 UTC: "Also missing punch"

## What already existed (checked in code)

- The day's calculation already finds lateness and early leave with HR's settings: `packages/modules/attendance/src/domain/calculation-exceptions.ts` raises `late_arrival` when the first clock-in is more than *shift grace in + policy late tolerance* minutes after the shift (core) start, and `early_departure` the same way with *grace out + early-departure tolerance*. Approved partial leave covering the time is not counted. The admin Attendance screens and the Late/early Excel report already use these.
- The employee's own read (`GET /me/attendance`) did not send them. The mobile app guessed "Late" itself from the shift start with a 1-minute margin, ignoring the grace HR set; it had no "Left early". The /me website showed neither.

## What changed

| Where | Change |
| --- | --- |
| API, own days | Each day carries `lateMinutes` and `earlyLeaveMinutes` from that day's `late_arrival` / `early_departure` (state open or resolved). Waived by HR or superseded by a newer calculation: no mark. Re-checked to be the caller's own. |
| Mobile app, My attendance | Pills "Late 25 min" / "Left early 20 min" (Arabic "تأخير 25 د" / "خروج مبكر 20 د") instead of "Worked"; new "Left early" count beside "Late" for the week. The app's own 1-minute guess is removed. "Missing times" renamed "Missing punch" / "بصمة ناقصة". |
| /me website, My clock-ins | Same Late / Left early pills. A past day with only one punch, a clock-out not after the clock-in, or a missed punch HR has not fixed reads "Missing punch" (before: "No clock-out", only for a clock-in without clock-out) and shows no duration (owner rule 15 Dec). |

"Munaxa" is not translated anywhere. No migration, no new permission, no new screen.

## Example

Shift 08:00-17:00, HR grace in 10 min:
- clock-in 08:08 -> no mark, day shows "Worked";
- clock-in 08:25, clock-out 16:40 (grace out 0) -> "Late 25 min" and "Left early 20 min".

The minutes are counted from the shift start (as on the admin side), not from the end of the grace.

## Tests

- API: new `self-service-punctuality.test.ts` (25/20 minutes, on-time day unmarked, waived / superseded / other person dropped); attendance module 159 tests pass, typecheck and lint clean.
- App: new `late_early_test.dart`; full Flutter suite 146 pass, `flutter analyze` clean.
- Website: `today.test.ts` missing-punch cases pass.

## Reaching the running Testing

- API and /me website: through Testing CD after the merge (automatic, about every 15 minutes, no Approve).
- App: needs the new APK / iPhone build that CI makes after the merge.
- A day calculated before the server update still shows its marks, because the exceptions were already stored; days with grace changed later keep the version they were calculated with.

## Deployed (checked 16 Dec 2026 ~09:30 UTC)

- [V] Testing runs Work `4bfada0` (contains `d7394be`): ECS `work-api` and `work-employee-portal` images tagged `testing-4bfada0`, rolled out 09:21-09:22 UTC. The API change and the /me website marks are live on Testing.
- [V] App builds with the change: Android APK `work-mobile-testing-1.0.45` or later (latest 1.0.46), iPhone `work-mobile-iphone-testing-1.0.67` or later (latest 1.0.73).
