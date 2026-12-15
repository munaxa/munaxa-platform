# Work app: a forgotten clock-out counted into the next day (15 Dec 2026)

Requested by Tamer (owner test in Testing, 15 Dec 2026, iPhone app 1.0.53): "when the employee
forgets to clock out it will keep counting working hours", with the example Tue 15 Dec
`17:00 – … · 31 h 18 min`. Owner rule for the fix: **a duration only when there is a start and a stop.**

Code: [munaxa-work#171](https://github.com/munaxa/munaxa-work/pull/171) **MERGED** `fd29661` (15 Dec 2026, all checks green; review [platform#468](https://github.com/munaxa/munaxa-platform/pull/468) 0 open C/H/M).

## What was on the screen

My attendance, week 9 to 15 Dec: Tue 15 `17:00 – … · 31 h 18 min` Working; Mon 14 `09:41 – … · 0 min` Late;
Sun 13 `12:05 – … · 0 min`; Thu 10 `09:00 – 11:42 · 0 min`; header This week 1 h 1 min, Late 5, Missing times 2.

## Evidence [V]

Read-only query of the Testing Work database (one-off ECS task on `munaxa-nonprod-work-migrate:32`,
`begin read only`, output in log group `/munaxa/nonprod/work-migrate`), employee EMP-2021-000004:

| Date | Punches (Amman time) | Server day |
| --- | --- | --- |
| Mon 14 Dec | clock-in 09:41:54, nothing after | worked 0, `missing_clock_out` (blocking) |
| Tue 15 Dec | **clock-out 17:00:40**, clock-in 17:00:52 | worked 0, `missing_clock_in` (blocking) + `missing_clock_out` |

Monday 09:41:54 to Tuesday 17:00:40 = 31 h 18 min: the number on the screen.

## Cause [V]

The app decided "at work" from the last punch it had been sent (yesterday's and today's punches).
Monday's open clock-in was the last one, so on Tuesday:

1. the punch picker pre-selected **Clock out**; the first press made a clock-out (dated Tuesday,
   so Tuesday also got a "missing clock-in"), then the employee clocked in;
2. the app's "worked today" paired Monday's clock-in with Tuesday's clock-out and added it to
   today's row.

The server's own day calculation was correct: Monday 0 min with a missing clock-out, nothing invented.

## Fix (munaxa-work#171)

- **API**, `attendance.my-attendance`: new `openSince` and `openDate`, the clock-in that a clock-out made
  now would still close. It uses the same rule that dates punches (`attributedDate`): today's clock-in,
  or yesterday's for a shift through midnight or work through midnight within the policy's longest
  interval (16 h default). A clock-in forgotten on an earlier day is not open.
- **Mobile app**: "at work", "on a break", the suggested punch and the Working row use it; a forgotten
  clock-in is never offered to be closed. Owner rule: no running hours on an open day; a day missing its
  clock-out shows `09:41 – …` with no "0 min"; Home "Worked today" counts only today's closed stretches.
- **Employee website**: today's worked time counts closed stretches only. It already ignored other days.

- **Review M-1 (fixed in `4f100a0`)**: a past day with a clock-out and then a clock-in never closed
  (the owner's Tuesday) has both times but is a missed punch: the app shows its start only, the Missing
  pill, and counts it in the week's Missing figure. A duration shows only when the clock-out is after the
  clock-in and the server lists no missed punch on that day. Widget test `test/open_day_test.dart`.

Overnight shifts (work#145, audit C-4/F1) still work: covered by new tests on both server and app.

## Tests [V]

- Attendance module: 155 passed (new `own-open-stretch.test.ts`), `tsc` clean.
- Mobile: `flutter analyze` no issues, `flutter test` 145 passed.
- Engineering standards check: no violations. Employee website tests and lint run in CI.

## Other things on the same screen (not this bug) [V]

- **Thu 10 Dec `09:00 – 11:42 · 0 min`**: correct for the punches recorded. HR's correction put a
  clock-in at 09:00, and there was another clock-in at 11:42:48 before the only clock-out at 11:42:59,
  so only 11 seconds pair up; the earlier clock-in is an open `missing_clock_out` exception for HR.
- **This week 1 h 1 min**: the 61 minutes are from Wed 9 Dec, a day on leave on which the person also
  clocked in 12:47 to 13:48 (`worked_on_leave` warning). The row shows "On leave", so the total looks
  higher than the rows.
- The Monday and Tuesday punches in Testing stay as they are: HR fixes them (or the employee asks HR
  from the app), as for any missed punch.

## Security review

Independent review (thread "Review forgotten clock-out fix security"): 0 Critical, 0 High, 1 Medium
(M-1 above, fixed), 0 Low, 3 Info accepted (a night worker's Today counts only punches dated today; 3-4 extra
reads per call; a clock-in forgotten late morning stays open up to the policy's 16 h, as since work#145).

## Deployment [O]

Not deployed. Needs the Work API and employee website images and new app builds (APK and iPhone);
no migration, no role change. Old apps on the new server and new apps on the old server both behave
at least as well as before.
