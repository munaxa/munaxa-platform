# Work employee website redesign (10 Dec 2026)

**Result:** the employee website (`/me`) and the team website (`/team`) are rebuilt after the
owner's 9 mockups in **munaxa-work#146** (branch `claude/project-thread-0kf1uo`). Not deployed.

## What the owner asked and decided

- 10 Dec 2026: "Redesign the employee website as attached" with 9 mockups: Home, My Requests,
  My Clock-ins, Balances, Overtime and expenses, My Payslips (+ detail), Announcements, My Profile,
  My Team.
- **[O] 08:14 UTC:** "Everything in the mockups but without important flag and star on
  announcements". So built: top-bar search (Ctrl K), alerts bell, Extra hours, Attendance requests.
- **[O] 08:16 UTC (card):** Attendance requests shows missed punches and HR's fixes only.
  Employees still cannot ask for a correction (9 Dec rule: only HR corrects).
- **[O] 08:24 UTC:** banner picture is the owner's own Petra photo (he confirmed he took it).
  A Trip.com picture link was not used (owned by Trip.com).

## What was built [V]

| Page | Now |
| --- | --- |
| Frame (both sites) | Dark maroon side menu with groups, white top bar (search Ctrl K, language, bell, account menu), maroon banner with the Petra picture, tinted tiles. Arabic RTL and dark theme colours. |
| Home | Welcome banner (employee no., person no., manager), 4 tiles, quick actions, leave ring, attendance today, latest requests, leave calendar, announcements. |
| My requests | Leave and claims together, status tabs with counts, type and range filters, 10 a page, rows open in place. |
| My clock-ins | Month tiles, days with status, today's timeline, monthly summary. |
| Attendance requests (new) | Missed punches (last 14 days) and HR's fixes (last 31 days). Read only. |
| Balances | Tile per leave type, Extra hours, overtime waiting, year table, year picker, overtime summary. |
| Overtime and expenses | Same forms and claims, two-column panels. |
| My payslips + detail | Tiles, table with open/download, earnings and deductions panels, Download PDF. |
| Announcements | All with count, newest/oldest, both languages. No Important flag or star (owner). |
| My profile | Panels with icons. |
| My team | Member picker, employee number, Open my own leave, Waiting for my decision with count and Approve/Reject, claims and leave rows with details. |

Bell: employees see unread announcements and days with a missed punch; managers keep the waiting list.
Search: on the page only (the reader's pages and announcements; team site adds the team's people).

### Mockup errors fixed instead of copied
- Today with a clock-in shows **At work** (mockup showed Absent); a past day without clock-out shows **No clock-out**.
- Amounts grouped `900.000 JOD`, `1,313.500 JOD` (mockup showed `900,000 JOD`).
- No REQ numbers (Work has none).

### Server change
`GET /api/v1/me/attendance` adds `recentFixes`: the reader's own applied HR fixes of the last
31 days (day, kind, punch kind, time, fixed at). No corrector, reason or ids. Test added.

## Checks [V]
- employee-portal: typecheck, lint, vitest 31/31. manager-portal: typecheck, lint, vitest 22/22.
- attendance module: tsc, vitest 139 passed (23 DB tests skipped locally).
- Screenshots below from a local run against a mock API with sample data (EN, AR, dark, phone).

## Security notes [V]
- `recentFixes` reads corrections by the employment that the session resolves (audience port),
  then filters again to that employment and `applied`; nothing from the request names a person.
  Test proves another employee sees none and the reason text is not sent.
- Search and bell use only what the page already read for the reader; labels are rendered as text.
- Team member filter (`?member=`) only narrows the team list already read; an unknown id shows everybody.
- No new endpoint, permission or role. Existing approve/reject server actions are unchanged.

## Not done / next
- **[O]** Not deployed. Deploy = employee-portal + manager-portal + API images on the next Testing start.
- Duration units in Arabic still read "h"/"min" (existing behaviour, not changed here).

## Screenshots
01-home, 02-my-requests, 03-my-clock-ins, 04-attendance-requests, 05-balances,
06-overtime-and-expenses, 07-my-payslips, 08-payslip-detail, 09-announcements, 10-my-profile,
11-my-team, 12-my-team-one-member, 13-home-arabic, 14-home-dark, 15-home-phone,
16-alerts-bell, 17-search (all `.jpg` in this folder).
