# Work fixes from the owner's test, 17 Dec 2026

Requested by Tamer while testing Munaxa Work on Testing (17 Dec 2026, 10:02 to 11:49 UTC). He said "start fix" at 11:49 UTC. His picks at 11:59 UTC: item 2 leave types as cards, item 7 option B (steps and totals on top, side menu), item 19 option B (Settings > Pay with tabs under the heading).

- Pull request: munaxa/munaxa-work#184, merge commit f16b3de (merged 17 Dec 2026)
- Security review: 2026-12-17-work-owner-test-fixes-security-review (0 Critical, 0 High, 0 Medium, 2 Low, 6 Info)
- Not deployed. Testing is off. The next Testing start needs 1 Work migration (`20261217120000_payroll_result_checks`), a new app build (Android and iPhone), and no role reseed.

## What was built (31 items)

| # | Item | What changed |
|---|------|--------------|
| 1 | Tables keep their header row | Admin, /me and /team: table headers stay visible while scrolling (sticky, wrappers scroll inside 75% of the screen). |
| 2 | Leave standing type filter | Leave types shown as cards (name and days left); click a card to filter. |
| 3 | Set leave days from Leave standing | "Set leave days" button opens the Leave settings card with the person and type already chosen (needs leave.entitlement.manage). |
| 4, 6 | Leave setup in Settings | Leave types, Policies and Leave setup live under Settings > Leave; the page tabs now sit above the section buttons. |
| 5 | Approval rules look like leave types | One card per rule with its steps as a chain, Publish/Apply to company on the card, Change steps and limits below. |
| 7 | Pay run page | Option B: steps and totals panel on top, side menu on the left, one part at a time. |
| 8 | Back to the run | An employee's pay result opened from a run has "Back to this pay run". |
| 9 | Checked tick per employee | New table `payroll_result_check` (tenant-scoped, row-level security). PUT /payroll/results/:id/check and GET /payroll/runs/:id/checks, both need payroll.read-result. Saved per run and employee, seen by all reviewers, survives reload. |
| 10, 11 | Run payroll list and pay runs | One month-by-month table: month first, dates, plain words for kind (Normal / Redo after a reversal / Reversal) and status, run number per month, action. |
| 12 | Sick leave: no "brought from last year" | The app shows that line only when days were brought over. |
| 13 | No "Changed by HR" line | HR changes are counted inside "Given this year". |
| 14 | Annual leave bar looked empty | The "left" part had the same colour as the empty bar, so a bar with nothing taken looked empty. Left is now a clearly darker colour. "Given this year" shows given plus HR changes, so the lines add up. |
| 15 | Bonus/allowance pay item would not save | Server now accepts the country pack's treatment codes (letters, digits, dot, underscore, hyphen); tested through the real API validation. Errors show plain words, never a pattern. Allowance short code: underscores and spaces become hyphens. |
| 16 | Salary form "Job" | Now "Employee", with a search box. |
| 17 | Add an adjustment | New form on the Adjustments tab (employee, pay item, new amount, from date, reason, note) using the existing POST /compensation/adjustments. |
| 18 | Add a bonus | Moved from the top of Compensation into the One-time pay tab. |
| 19, 20 | Pay setup | Settings > Pay with tabs: Allowances, Pay plans, Salary structures, Pay items, History, Imports, and Payroll's own settings. |
| 21 | History showed IDs | Employee name and number, the person who decided, plain words for values, one date format. |
| 22 | Change pay setup | "Change" on pay items (name, tax/SSC treatment, prorate) and pay plans (name). PATCH /compensation/components/:id and /compensation/plans/:id, row version checked, retired versions refused. Finalized pay keeps its lines; the change counts from the next calculation. |
| 23 | Loans on payslips | Code check plus a new test: loan or advance, calculate, finalize, payslip shows the instalment and net pay is lower by it. Payslip line now reads "Other deductions (Loan)" / "Other deductions (Salary advance)" in admin, /me and the app PDF (English and Arabic). |
| 24, 31 | Claims as tables | Expense claims, overtime and work from home: tables with employee, kind, date, amount or time, status, approvals, document. Waiting rows have Approve/Reject with the comment in a small pop-up. Amounts grouped by thousands (9,000.000). |
| 25 | Loans report | Now "Loans and advances": every loan (open, repaid, cancelled) with date recorded, first month, amount, instalments, repaid, remaining, status and note; second sheet with every repayment by pay month. |
| 26 | Letter text per kind | Employment, salary, experience and embassy letters each start with their own English and Arabic text; Other starts blank. Picking another kind swaps the text unless HR already changed it. |
| 27, 28 | Setup only in Settings | Letter types are created inside Settings (Back returns there). Working pages keep a small gear shortcut that opens the Settings page, and the menu highlights Settings. |
| 29 | App map dot disappeared | Cause: since 16 Dec (work#181) Home shows a saved picture of the map, and the map's picture leaves out the dot. The dot is now drawn over the picture. The extra "© OpenStreetMap" label was removed; the map picture keeps its own. |
| 30 | Map pill | Shows only "within 13 m" (or the place name when known). |

## Checks

- CI on the final commit: all green (Lint, Typecheck, Test, Build; Images; Mobile; Standards; Product isolation; Store check)
- Security review: no Critical, High or Medium. Open Lows (follow-up, not blocking):
  - L-1: changing a pay item's tax/SSC treatment is saved in place with only "updated by/at"; the old value is not kept in History. The compensation history table is per employee, so keeping it needs a small table change. Proposed as a follow-up.
  - L-2: anyone with payroll.read-result (also the payroll approver) can tick; unticking removes the row, so who unticked is not kept. Owner call.

## Not done or limits

- Item 23: no live payslip picture. The automated test covers the full path; a live check fits the next Testing start.
- Item 25: the repayments sheet shows the pay month, not the run number (the loans list does not carry it).
- Item 26: job title, national ID or passport number placeholders for experience and embassy letters are not added (server change; ask first).
