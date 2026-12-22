# Work attendance "first in, last out": independent security and correctness review

- **Date:** 22 Dec 2026
- **Reviewed:** [munaxa-work#196](https://github.com/munaxa/munaxa-work/pull/196), branch
  `claude/project-thread-64npmu`, commit `9ae91b3` ("Attendance: count each day first in, last out")
- **Built by:** thread "Redesign Work attendance day page" (it merges; this reviewer does not)
- **Owner decision behind it (22 Dec 2026):** "Why not use fifo" and "If the user have leave he should
  submit it on the application": a day runs from its first punch to its last, whichever button each
  was; time away without leave counts as worked; approved part-day leave is cut out where it sits.
- **Scope:** pay correctness (leave counted twice, overtime from time away), tenant and permission
  scope of the extended Leave view, digest and recalculation, days already calculated or in
  finalized payroll after the version change, night shifts. Review only: nothing pushed to the PR,
  no AWS call, Testing stays off.

## Result

**0 Critical, 1 High, 1 Medium, 2 Low, 4 Info.** H-1 and M-1 should be fixed before merge.

Method: read the full diff (16 files) and the code it relies on (recalculate use case, day
aggregate, ingest attribution, open-stretch, payroll deductions, Leave duration rules); ran the
domain `calculate()` on the scenarios below with Node 22 (`--experimental-transform-types`, a
resolve hook, the repository's own `calculation-test-inputs.ts`). Results marked [V] were run.

## Findings

### H-1 (High, pay, regression): a day that ends on a clock-in after a clock-out closes silently

`pairing.ts` now makes one span from the first to the last clock punch and reports `unmatched`
only when there is a single punch. A day **in 08:00, out 12:30, in 13:00** (last clock-out forgotten)
therefore ends at 13:00 with no missing-punch exception.

[V] `calculate()` on the 08:00-17:00 test shift: worked 270, **absence 240**, exceptions only
`early_departure: warning`. The mirror case **out 12:30, in 13:00, out 17:00** (morning clock-in
forgotten) gives the same: worked 270, absence 240, only `late_arrival: warning`.

Why it matters: `packages/modules/payroll/src/domain/deductions.ts` deducts `absenceMinutes`; with no
blocking exception the day can be approved and frozen, so the person loses 4 hours of pay without
anyone being asked, and the missed-punch alert / punch-fix request (which key on
`missing_clock_out` / `missing_clock_in`) never fire. Before this PR both days were blocking.

[R] Keep the owner rule for the cases he asked about (in + in, out + out count first to last), but
when the last clock punch is a `clock_in` and an earlier `clock_out` exists that day, keep a blocking
`missing_clock_out` on that clock-in; when the first clock punch is a `clock_out` and a later
`clock_in` exists, keep a blocking `missing_clock_in`. Add both as tests.

### M-1 (Medium, pay, night shifts): hourly leave after midnight is placed on the wrong date

`leave-windows.ts` places hourly leave with `instantAt(attendanceDate, startLocal, zone)`. For a
shift 22:00-06:00, leave 02:00-04:00 belongs to the next civil date, so the window is put 20 hours
early, before the first punch, and nothing is cut.

[V] Punches 22:00 to 08:00 next day, approved leave 02:00 (120 min): **worked 600, overtime 120,
leave 120**. Expected: worked 480, overtime 0, leave 120. The time away is paid as worked and as
overtime while also using leave.

[R] Use `dateWithinShift(shift, attendanceDate, startLocal)` (already used by `wallWindow` for
breaks) when placing hourly leave, and add a night-shift test.

### L-1 (Low): leave that cannot be placed is taken off in full and uncapped

A piece with no `startLocal` and no shift (old rows, or half day with no shift instants) is
subtracted from worked time in full (`unplacedMinutes`), while `leaveMinutesOf` caps leave at the
expected minutes. If that leave really sat before the first punch it is taken off twice (absence
then deducts it again). [R] Cap `unplacedMinutes` at the day's expected minutes (or at leave
counted), and raise an information exception so HR can see an unplaced leave.

### L-2 (Low): app and employee website "today" figure runs to the latest punch of any kind

`apps/employee-portal/src/attendance/today.ts` and `apps/mobile/lib/src/api/models.dart` count to
the latest punch including break punches; the server ends the span at the last clock-in/clock-out.
Example: in 08:00, break 12:00-12:30, nothing else: the app shows 4 h, the server shows a missing
clock-out and 0. [R] End the client span at the last `clock_in`/`clock_out`, as the server does.

### Info

- **I-1 Leave view scope: OK.** `half`, `startLocal`, `endLocal` are added to the internal
  `leave.approved-leave-for` / `leave.approved-leave-affecting` queries, which keep their
  `LeavePermissions.read` check and the same tenant-scoped `requestDays.covering` store. Only
  Attendance's server-side adapter (`apps/api/src/attendance/leave.directory.ts`) reads them; no
  new HTTP response carries them. The data is the same employee's own approved leave times.
- **I-2 Version 3 and old days.** The version is part of the digest, but nothing recalculates days
  by itself: a day is redone only when it is marked stale (new punch, correction, leave, roster,
  schedule). **Locked (frozen) days refuse** (`day_locked`), keep their figures and get a
  `late_event_after_approval` warning, so finalized payroll snapshots are not rewritten. An open
  month will hold a mix of version 2 (pairs) and version 3 (first-last) days; an approved but not
  frozen day that is recalculated goes back to `calculated` and needs approval again. [R] decide
  whether to mark the open period's unlocked days stale once after deploy, and say so to the owner.
- **I-3 Overtime from time away** is now possible by the owner's rule (time away without leave is
  worked). It is created as `overtime_candidate`, blocking only where the tenant set
  `overtimeRequiresApproval`; tenants with it off will be paid that time as overtime.
- **I-4 "Open" day vs first-last (pre-existing).** `ownOpenStretch` and `attributedDate` still treat
  a day ending on a clock-in as open. After in 08:00 + in 17:00 the app shows "at work since 17:00",
  and a clock-out within 16 h attaches to yesterday, making yesterday's span longer than the
  policy's maximum interval (0 worked, blocking `invalid_punch`). Worth one line to the owner.
- Digest: `leavePieces` adds minutes, half and start to the digest, so moving a leave re-runs the
  day [V test in PR]. Breaks: a punched break after the last clock-out is still deducted from the
  span; with the scheduled unpaid break deducted anyway the result was the same in the test
  (worked 510) [V].

## Status

Sent to the building thread on 22 Dec 2026. Re-check of the fixes will be added as
`01-recheck.md` in this folder.
