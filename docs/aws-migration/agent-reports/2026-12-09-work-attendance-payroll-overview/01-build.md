# Build: attendance and payroll Overview pages (9 Dec 2026)

Owner decision 9 Dec 2026 18:32 UTC (card): **Build all except department filter.**

Pull request: [munaxa/munaxa-work#143](https://github.com/munaxa/munaxa-work/pull/143) (branch `claude/project-thread-4c2mb1`, commit `2fc6bb9` on main `0b6bbd1`).

## What was built (admin web only)

### Attendance (`/attendance`, now opens on Overview)
- Day stepper (`?date=`), never moves past today.
- Tiles: expected, at work (%), late (%), absent with no reason, not in yet, missed punches (last 2 weeks).
- 7-day bar chart, one `GET /attendance/dashboard?onDate=` per day; "Off" when nobody was expected.
- Ring for the chosen day; first 6 exceptions with employee names and an "All N exceptions" link.
- Header: Download Excel (existing daily attendance report, needs `attendance.export`) and Recalculate.
- Old views (Exceptions, Days, Corrections, Clock-in areas) unchanged behind the coloured buttons; recalculation notice still shown when above zero.

### Payroll (`/payroll`, now opens on Overview)
- Month stepper (`?period=`).
- Tiles: net pay with change on the month before, people in the run, awaiting approval, problems to fix, finalized this month; runs to recalculate tile appears only when above zero.
- Pay steps card: calculate, fix problems, approve, finalize, pay the bank, showing where the chosen run is.
- Recent pay runs: gross, deductions, net summed per currency (exact integer arithmetic) from `GET /payroll/runs/:id/deductions`; money columns hidden if the reader may not read results.
- Quick actions: calculate payroll, bank transfer list, payslips, payroll reports.
- Social security (company and employee share), income tax and national contribution totals of the chosen run, marked final only after finalize.
- Pay runs, Pay periods, Loans, Reports and Pay setup are page buttons, each permission-gated. The side menu keeps one Payroll entry. Forms return to the view they came from.

## Not built
- Department filter and column (attendance days carry no department yet; would need server work).
- "Import salary changes" from the reference (no such feature in Work).

## Checks
- Admin app: 107 test files, 1,088 tests pass; typecheck, eslint, prettier and localization check clean.
- Screenshots (local mock data, English and Arabic): `built-*.png` in this folder.

## Deploy
Not deployed; Testing stays off. Next deploy needs only a new Work admin image: no API, migration or role change.
