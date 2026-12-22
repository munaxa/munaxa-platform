# Work attendance: count each day first in, last out (22 Dec 2026)

Owner ask, thread "Redesign the attendance day page". Owner decision (22 Dec 2026, 18:26 UTC):
"If the user have leave he should submit it on the application". The day runs from the first
clock punch to the last, whichever button was pressed. Time away in between counts as worked
unless the person asked for leave. No company setting.

## What changed (munaxa-work#196)

- `packages/modules/attendance/src/domain/pairing.ts`: one worked span from the first clock-in or
  clock-out to the last. Two clock-ins (forgot to press clock out) count first to last.
  A day with one clock punch has no end and stays `missing_clock_out` / `missing_clock_in`.
  After the security review: a day ending on a clock-in after an earlier clock-out (in, out, in)
  stays blocked as `missing_clock_out`, and out, in, out stays `missing_clock_in`.
- `leave-windows.ts` (new): approved part-day leave is cut out of the span where it sits: hourly
  leave from its start time (placed on the next morning for a night shift), a first half from the
  shift start, a second half up to the shift end. Leave that cannot be placed is taken off the
  total, capped at the expected day. Leave taken before the first punch is never taken off twice.
- `calculation.ts`: `CALCULATION_VERSION` 3; the inputs digest includes the leave pieces.
- Leave module: the internal approved-leave view now also gives half, start and end time
  (same `leave.read` and tenant store, no new HTTP route). Attendance sums all part days on a date
  (before, only the first was read).
- App (`models.dart`) and employee website (`today.ts`): the "worked today" figure uses the same
  rule, ending at the last clock punch.
- Unchanged: break punches, unpaid scheduled breaks, the too-long interval limit, duplicates.

## Checks

- Attendance module: 190 passed, 23 skipped (database tests run in CI). Leave: 151 passed.
- Employee website `today.test.ts`: 9 passed. tsc, eslint, prettier, standards clean.
- CI on the PR: see munaxa-work#196.

## Security review

Report `2026-12-22-work-first-in-last-out-security-review/` (platform#568 re-check):
1 High (forgotten last clock-out closed the day), 1 Medium (night-shift hourly leave placed on the
wrong date), 2 Low (unplaced leave uncapped; app counted to break punches). All fixed in 0564a04;
re-check 0 open.

## Notes

- Days already calculated under version 2 are redone only when they are marked stale; frozen days
  keep their figures. Nothing marks an open month stale on deploy.
- Pay: payroll never pays attendance's extra time (`overtimeCandidateMinutes` is carried, never turned into an earning line, ADR-0065). Overtime is paid only from an overtime claim the employee submitted and that was approved (owner asked to confirm, 22 Dec 2026).
- Not deployed. Testing is off. Next Testing start needs new app builds (APK and iPhone) for the
  app figure; no migration.
- Page design pick for the attendance day page is still with the owner (mockups on the design
  canvas, updated to this count).
