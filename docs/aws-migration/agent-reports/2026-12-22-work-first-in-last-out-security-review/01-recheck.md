# Re-check of munaxa-work#196 fixes at `0564a04`

- **Date:** 22 Dec 2026
- **Result:** all four findings fixed. **0 open Critical, High, Medium or Low.** Info items stand as
  written in [00](00-lead-orchestrator.md).

| Finding | Fix in `0564a04`                                                                                                                                                                       | Checked                                                                                                                                                                          |
| ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| H-1     | `pairing.ts` `unclosedEnds`: a last `clock_in` after an earlier `clock_out` stays `missing_clock_out`; a first `clock_out` with a later `clock_in` stays `missing_clock_in`. In+in and out+out still count first to last. | [V] in 08:00, out 12:30, in 13:00 now has `missing_clock_out: blocking`; out 12:30, in 13:00, out 17:00 has `missing_clock_in: blocking`. The day cannot be approved or frozen. |
| M-1     | `leave-windows.ts` places hourly leave with `dateWithinShift(shift, attendanceDate, startLocal)`.                                                                                    | [V] shift 22:00-06:00, punches 22:00 to 08:00, leave 02:00 (120 min): worked 480, overtime 0, leave 120 (was 600 / 120 / 120).                                                   |
| L-1     | Unplaced leave capped at the day's expected minutes.                                                                                                                                   | Read in diff; builder added a test.                                                                                                                                              |
| L-2     | `today.ts` and `models.dart` run from the first to the last clock-in/clock-out and count only breaks inside that span.                                                                 | Read in diff; matches the server rule. Portal test added.                                                                                                                        |

Builder reports attendance 190 tests, portal 9 tests, tsc, eslint, prettier and standards clean.

Open note (Info I-2, builder's decision): nothing marks an open month's days stale on deploy, so
days calculated before deploy keep the version 2 (pairs) figures until something touches them. Not
deployed; Testing stays off.
