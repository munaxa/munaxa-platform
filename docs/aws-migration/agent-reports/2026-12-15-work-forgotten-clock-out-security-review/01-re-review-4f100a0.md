# Re-review of M-1 at munaxa-work `4f100a0`

- **Date:** 15 Dec 2026
- **Commit:** `4f100a0` "Work app: a day with a clock-in left open is missing, never a duration (review M-1)", on top of `2169598`.
- **Changed:** `apps/mobile/lib/src/ui/screens/attendance_screen.dart`, new test `apps/mobile/test/open_day_test.dart`, `fake_backend.dart`. App display only; no server or permission change.

## M-1: fixed [V]

- New `_closed(d)`: a day is closed only when it has a clock-in and a clock-out **after** it.
- `_isMissing(d, data)`: a day before today (not a rest day) is missing when one side is absent, when it has a clock-in but is not closed, or when the view's `missedPunches` lists that date (open `missing_clock_out` / `missing_clock_in` exceptions from the server).
- The row shows `in – out · duration` only when the day is closed **and** not missing; otherwise `in – …` with the Missing pill. Missing now wins over Late.
- The week's Missing figure uses the same rule.

Owner's Tuesday (clock-out 17:00:40, then clock-in 17:00:52, never closed): from Wednesday, `17:00 – …`, Missing, counted. The in 08:00 / out 12:00 / in 13:00 forgotten case is caught through `missedPunches`. The new widget test covers the owner's Tuesday.

## Notes

- Info (pre-existing, unchanged): a past day with only a clock-out shows "Absent" on its row while the week figure counts it as Missing.
- CI at review time: Standards, Product isolation passed; the Mobile job's Flutter tests passed but its Android build step failed on a Gradle plugin download (network error resolving `dev.flutter.flutter-plugin-loader`), not on this change. A re-run is the builder's call.

## Result after re-review

**0 open Critical, High or Medium.** 0 Low, 3 Info accepted by the builder (I-1 to I-3 in [00](00-lead-orchestrator.md)).
