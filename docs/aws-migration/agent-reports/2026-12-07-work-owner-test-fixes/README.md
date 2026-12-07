# Work fixes from the owner's 7 Dec test, and yearly leave days

Date: 7 Dec 2026. Thread: "Fix Work issues from today's test". Owner: Tamer.
PRs: munaxa-work#124 MERGED `25322e1` (all Work changes), munaxa-identity#71 MERGED `fa72490` (HR manager sets the company weekend).
Not deployed: Testing stays off until the owner says start.

Labels: **[V]** verified, **[E]** estimated, **[R]** recommended, **[U]** unverified, **[O]** owner action required.

## What the owner asked, and what was done

| # | Owner ask | Done |
| - | --------- | ---- |
| 1 | A cancelled request disappears from my list | App and employee website hide withdrawn and cancelled requests and claims [V tests] |
| 2 | Cancel a leave with some approvals but not all | Allowed while any step is still waiting [V tests] |
| 3 | Employee website: day leave is date to date, no hours | Days off form is a date range; hours only for hourly types [V screenshot] |
| 4 | Employee website menu: Home dashboard (me and my manager), Requests with reason, Attendance history, Balances + extra hours, Pay (payslips), other tabs | Built: Home, Requests, Attendance, Balances, Claims, Pay, Profile; English and Arabic [V screenshots in /mnt/project-files/designs/2026-12-07-employee-website/] |
| 5 | Leave days skip the weekend; HR manager sets the weekend | Leave already skipped the working calendar's rest days; the HR manager role now gets `organization.calendar.manage` (identity#71) and a Weekend card on leave set-up [V tests] |
| 6 | Admin shows a UID instead of the approver's name | Names come from the Identity profile when the person has no job link [V tests] |
| 7 | Reem used next year's days with no alert | Requests over the balance (counting requests still waiting) are refused with a clear message; HR can open days from next year for one person and type, with a note; they end by themselves on 31 Dec [V tests] |
| 8 | No push on the manager's phone | Cause: the testing APK was built without the Firebase settings; the APK workflow now passes them. Push also needs the owner's Firebase setup (work#113) [O] |
| 9 | Leave, Claims and overtime, Leave types pages need colour | Coloured chips, figures, coloured cards [V tests] |
| 10 | Admin site signs out while working | Measured on Testing: sessions were renewed only after 8 quiet minutes on one page. All three websites now renew on any key, click, touch or scroll more than 2 minutes after the last renewal; tabs share one renewal [V tests] |
| 11 | Manager app, Coming up shows the leave type | Done [V Flutter tests] |
| 12 | App: choose the punch on the main page, same-size choices | Same-size tile grid on Home, then "Punch: X" [V Flutter tests, 88 pass] |
| 13 | Annual days by years of service (0-5 years 14, after 5 years 21, some after 3 years 18); HR manager defines it; adjust one employee | HR manager sets bands per day-leave rule; HR sets one person's own yearly days with a note (nobody sets their own) [V tests] |
| 14 | Last year's days are used first; the year before that is lost | Unused days move to the next year and are spent first; what is left of them at the next close lapses, never carried twice. Owner's example (14 + 14, the 2024 days gone) is a test [V tests] |
| 15 | Days are earned monthly (14/12 a month), total exactly 14 | The year's grant is one exact entry; a twelfth becomes usable at the start of each month, rounding settled in the last month; the request check and the balances screens use it [V tests] |

"Start a leave year" (HR): closes the year before and gives everyone the year's days. Safe to press twice; only a year that has ended can be closed.

## Security reviews (independent)

1. First 12 fixes: 0 Critical, 0 High, 1 Medium, 5 Low. Fixed:
   - M-1: drafts are weighed again when sent.
   - L-2: hourly requests are weighed by their hours.
   - L-4: days opened ahead end on 31 Dec.
   - L-5: the list of days opened ahead needs `leave.adjust`.
   - Info: the refresh page shares the tab lock.
   - Residual: L-1, two requests sent at the same instant can both pass the balance check. L-3, waiting requests reserve days (intended).
2. Yearly days: 0 Critical, 0 High, 3 Medium, 6 Low, 4 Info. Fixed:
   - M-1: one grant per person per leave year, whatever run gave it; a part-year run is refused.
   - M-2: the year close sums each balance from the ledger.
   - M-3: close and expiry touch only people the rule covers.
   - L-4: no silent switch of a rule's grant method; the audit records it.
   - L-5: only "already closed" counts as done.
   - L-6: no early close.
   - L-7: screens use each person's rule.
   - L-8: nobody sets their own days.
   - L-9: limits are in 8-hour working days.
   - Residual (Info): a run or close covers the first 1000 people; the employment lookup audit names the raise-request operation; earning is measured on the leave's first day, so a December leave can be booked in January.

Two older bugs were found by the new tests and fixed. The accrual run failed its own save after creating the run, so no run had ever granted days. Closing a year failed on a balance version.

## Checks [V]

- Leave: 124 unit tests, plus 32 Postgres integration tests run locally.
- Migration drift check: passes locally.
- Admin: 1012 tests. Employee website: 24. Manager website: 17. API: 867. Flutter: 88.
- Lint, typecheck, standards, dependencies and localisation checks are clean.
- OpenAPI regenerated.

## Next Testing start [O]

The owner says start. Then:

1. Merge any pending Testing pins.
2. Deploy.
3. Run migrations: `20261207100000_leave_advance` and `20261207120000_leave_yearly_days`.
4. Run seed-work-roles and restart Identity, so the HR manager gets the weekend right.
5. Build a new APK (1.0.16) with Firebase.
6. Set yearly days on Annual leave and press "Start a leave year" for 2026 to give this year's days.
