# Work admin website redesign, step 2 (10 Dec 2026)

**PR:** [munaxa-work#152](https://github.com/munaxa/munaxa-work/pull/152), branch `claude/project-thread-xgwoud`. Admin image only. **Not deployed** (Testing stays as the owner left it).

## What the owner asked (10 Dec 2026, his words)

1. "Redesign employment tab as attached but dont add start date dropdown, also when click on employee name keep it as is but when click on employment number do nothing"
2. "Make as attached the attendance tab, also add page number to navigate on fix these, and make the cards clickable to its name like when click on late card will show the late employee list"
3. "Redesign the exception page button in attendance like attached, also add a page number to navigate on exceptions"
4. "Redesign the days button in attendance to be like attached. Keep in mind all button pages under attendance should be unified"
5. "This is for correction button page"
6. "This for shift and rota, also check import there is no button to import and also add a template to download then fill then import". Owner picks on cards: imports **"Both"** (clock-ins and rota days), forms **"Build both forms"** (New shift, New rota).
7. "In same way redesign the clock-in areas button page"
8. "This attached for requests under leave tap, And make the 5 cards clickable to show who awaiting or away" and "all buttons like leave waiting hr, requests, balances, leave types… should follow the design"
9. "For claims and overtime, it should not be under attendance, claims i think under pay and overtime under attendance or leave tab". Recommended Attendance for overtime; owner: **"Ok"**.

## What was built

| Area | Result |
|---|---|
| People > Employment | Mockup layout: Total, search, Status / Type / Sort (no Start date filter), table with page numbers. Name opens the job; employment number is a plain tag (no link). Mockup's "Employee #" column duplicated the employment number, so it shows Department instead. |
| Attendance (all tabs) | One shared top: heading, pill tabs, the same tiles, filter row, table panel, Review/View + ⋮ menu, page numbers. |
| Overview | Date stepper, 6 tiles that open their people list (Late opens the late list), 7-day chart, day ring, Fix these with page numbers. |
| Server fix | Dashboard counted every late exception including ones superseded by recalculation (the mockup's "Late 400%" with 1 person), and "At work" as 0 while people were clocked in. Now counts distinct days (`dayCounts`, unit tests). Shares capped at 100%. |
| Exceptions / Days / Corrections | Mockup filter rows and tables, page numbers. Weekday computed (mockup said Wednesday for Thursday 10 Dec). No Excel button where no export exists. |
| Shifts and rota | Tiles, Shifts / Rota switch, shifts table with search, Status, Type and paging, Rotas panel, **Import** button, **New shift** and **New rota** forms. |
| Imports | Excel templates to download (`/attendance/templates/punches`, `/attendance/templates/rota`, English and Arabic). Upload .xlsx or .csv; every row checked (employee number, real date, time, In/Out, shift name or code, Rest/Holiday/Off site); result names the first bad row. Goes through Attendance's existing `POST /attendance/imports` and `POST /attendance/roster`, so permissions stay `attendance.import` and `attendance.roster.manage`. |
| Clock-in areas | Same top, tiles, tables (people rules paged), map kept. |
| Overtime and work from home | New Attendance tab: overtime and WFH claims, decisions and claim types (moved from Leave). |
| Leave | One section with tabs: Requests (mockup), Balances, Waiting list (HR and company doctor steps), Leave types, Policies, Leave setup. Five clickable tiles on every tab: Awaiting decision, On leave today, Approved this month, Rejected this month, Published policies. Each opens the matching request list. |
| Pay > Expense claims | Expense reimbursement claims moved here (new menu line). `/leave/claims` now redirects to Attendance > Overtime. |

## Left out or changed from the mockups (need a new server read)

- Shifts tiles "Assigned schedules" and "Unassigned employees": Attendance has no list of rota assignments. Tiles show shifts in use, rotas in use, rota days (last 30 days) and people on the rota instead.
- Leave tile "Leave days consumed": no total in the API. "On leave today" shown instead (owner asked for "away").
- "Approved today / Rejected today": the request list has no decision-date filter, so the tiles count this month's leave.
- Free-text search on leave requests: the Employee filter searches by name and number instead.
- Row checkboxes in the mockups: there is no bulk action to run on them.

## Checks

- `tsc` clean, `eslint` clean, Prettier 3.9.6 clean.
- Admin vitest: 119 files, 1150 tests pass. Attendance module tests pass (new `dashboard-counts.test.ts`).
- `check-standards`, `check-localization`, `check-dependencies`, `check-architecture` pass.
- Every page opened in a local preview against a mock API (24 screenshots in this folder, English, Arabic and dark). The preview found one real bug, fixed before the report: a server-action file exported a plain function, which Next.js refuses at build time.

## Screenshots

01 Employment, 02-03 Attendance overview (+ late list), 04 Exceptions, 05 Days, 06 Corrections, 07 Shifts, 08 Rota and imports, 09 New shift, 10 New rota, 11 Clock-in areas, 12 Overtime and WFH, 13-14 Leave requests (+ Awaiting filter), 15 Balances, 16 Waiting list, 17 Leave types, 18 Policies, 19 Leave setup, 20 Expense claims, 21-22 Arabic, 23-24 dark.

## Next

Merge #152 after the owner's go-ahead. Deploy = admin image only, at the next Testing start.
