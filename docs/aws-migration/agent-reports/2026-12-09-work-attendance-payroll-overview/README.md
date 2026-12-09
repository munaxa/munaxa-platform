# Work: attendance and payroll overview pages from the owner's reference design

Date: 9 Dec 2026. Requested by Tamer (owner): "This design for attendance and payroll, check if it
can implement on work, show me before apply to approve".

**Status: mockups only, waiting for the owner's approval. No code changed in munaxa-work, nothing
deployed, Testing stays off.** Ideas taken from the reference image only; the look is Work's own
(dark maroon menu, Work top bar, the 6 Dec grouped menu, the coloured view buttons from work#142).
"Munaxa" is not translated anywhere.

- Mockup canvas (owner's private artifact): https://claude.ai/artifact/MXEhAyobGkG8JC4PfP2kcT
- Screens: [1-attendance-overview.png](1-attendance-overview.png), [2-payroll-overview.png](2-payroll-overview.png)
- Checked against munaxa-work main `0b6bbd1` (work#142) **[V]**. Figures in the mockups are samples.

## Answer

Yes, both pages can be built in Work. Most of the reference already exists in Work as data; what is
new is mainly how it is laid out. Three kinds of parts:

1. **Already in Work, only moved** (no new feature).
2. **NEW on screen, data already in Work** (no server change, but a new screen part, so it needs the
   owner's yes under the 2 Dec rule).
3. **NEW + server work** (needs an API change too).

## Attendance overview

| Part of the reference | In Work today | Kind | Notes |
| --- | --- | --- | --- |
| Tab row (Overview, Exceptions, Days, Corrections, Shifts, Clock-in areas, Settings) | Coloured view buttons (work#142) | 1 | Add an "Overview" button first; "Settings" is already the menu's Settings group, so it is not repeated. |
| KPI tiles: expected, present %, late %, absent, pending, exceptions | `GET /attendance/dashboard` gives expected, present, late, absent with no reason yet, open exceptions, missed punches (2 weeks) **[V]** | 1 | "Not in yet" = expected minus present minus absent, the same sum the admin home card already shows. |
| Date picker with previous/next day | Dashboard takes `onDate` **[V]**; page always uses today | 2 | Small; other sections keep their 30-day window. |
| Today's status donut | Same counts as the admin home "Today at work" card | 1 | Reuses the home card's ring. |
| 7-day trend chart | No trend read; the dashboard answers one day | 2 | Built from 7 dashboard reads (one per day), no API change. A days-off day shows as "off". |
| Exceptions table (employee, issue, time, severity) | Open exceptions list + names and employee numbers (work#121) **[V]** | 1 | Exceptions carry minutes, not the clock time, so the row says "Late by 24 min". |
| Department under each name / "All departments" filter | Attendance dashboard and lists have no department filter; admin name lookup has no department **[V]** | 3 | Needs the API to filter by department and return it. |
| Actions menu | "Recalculate now" exists **[V]**; Excel export API `GET /attendance/export` exists, no admin button **[V]** | 1 + 2 | Shown as two plain buttons instead of a menu. |

## Payroll overview

| Part of the reference | In Work today | Kind | Notes |
| --- | --- | --- | --- |
| Tab row | Menu sub-items Pay runs, Pay periods, Pay setup (anchors on one page); Loans, Reports exist | 1 | Same coloured-button pattern as Attendance (owner's item 13 on 9 Dec). "Social security and tax" opens the existing statutory screens. |
| Month picker + main button | Pay periods + "Calculate payroll" **[V]** | 1 | |
| Tiles: employees, pending approval, finalized | `GET /payroll/dashboard`: runs awaiting approval, unresolved problems, finalized this month; run `populationSize` **[V]** | 1 | |
| Monthly payroll total and "vs last month" | Run view has no money totals; totals = sum of the run's results (gross, deductions, net) **[V]** | 2 | Summed on the admin side from existing reads, like the HR reports do. |
| Workflow steps (prepare, calculate, review, approve, finalize) | Run status and allowed actions (`payroll/lifecycle.ts`) **[V]** | 2 | Work's real steps: Calculate, Fix problems, Approve (another person, separation of duties), Finalize, Pay the bank (bank transfer list + journal). |
| Recent runs table with gross, deductions, net | Runs list exists without money **[V]** | 2 | Same sums per run. |
| Quick actions | Calculate payroll, bank transfer list, payslip print, payroll reports all exist **[V]** | 1 | "Import salary changes" in the reference does not exist in Work, so it is left out (would be a new feature). |
| Jordan statutory summary (SSC company, SSC employee, income tax) | Computed by the tax and cost reports from result lines (work#129) **[V]** | 2 | Same calculation shown as a card. |

## Waiting on the owner

1. Approve the look (or ask for changes) **[O]**.
2. Say yes to the NEW parts (trend chart, date picker, export button, payroll totals, steps card,
   Jordan summary card) **[O]**.
3. Say whether to add the department filter, which also needs server work **[O]**.

Nothing will be built until the owner answers.
