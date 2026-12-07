# Work HR reports as Excel (7 Dec 2026)

**Owner ask (Tamer, 7 Dec 19:16 UTC):** "Make a search on most hr platforms for what is the reports are needed to be extracted from hr system, then build the reports on munaxa work with extension xlsx".

**Outcome:** munaxa-work#127 (MERGED `4fc5ef4`) adds a **Reports** page to the Work admin (menu: Company → Reports) with 14 HR reports, each downloaded as an `.xlsx` file in English or Arabic. The independent security review found 0 Critical, 0 High and 0 Medium issues. The Lows that needed a code change are fixed. Nothing is deployed, and Testing stays off.

## 1. Research and the owner's choice

We looked at the standard report lists of BambooHR, Zoho People, Workday, Oracle HCM, SAP SuccessFactors, ZenHR, Jisr and Bayzat (ideas only, nothing copied). The reports they all offer group into people, time, leave and pay. From that we proposed 14 reports, with 10 recommended. A bank transfer list was dropped because Work holds no bank account data.

On the decision card (7 Dec 19:43 UTC) Tamer chose **"All 14 reports"**.

## 2. What was built

| # | Report | Choices | Sheets | Shown to holders of |
|---|---|---|---|---|
| 1 | Employee list | date, department | Employees, with job, manager, contract type, start date, probation, contract end | `employment.export` |
| 2 | Headcount | date, department | Summary, by department, by position, by contract type, by gender*, by nationality* | `employment.export` |
| 3 | Joiners and leavers | period, department | Summary with turnover %, joiners, leavers with years of service, leavers by reason | `employment.export` |
| 4 | Coming dates | until date, department | Probation ends, contract ends, ID expiry*, document expiry* | `employment.export` |
| 5 | Daily attendance | period ≤ 62 days, department | One row per person per day: status, first in, last out, hours, late, early, overtime, absence | `attendance.export` |
| 6 | Late and early | period, department | Per person, and each time | `attendance.export` |
| 7 | Monthly attendance summary | period ≤ 62 days, department | One line per person: days present, absent, on leave, hours, overtime, late/early, missing clock-out | `attendance.export` |
| 8 | Leave balances | date, department | Balance per person per leave type, in days or hours | `leave.export` |
| 9 | Leave taken | period, department | Each request, and totals by type | `leave.export` |
| 10 | Who is off | period ≤ 62 days, department | Calendar, and per-day counts | `leave.export` |
| 11 | Overtime and reimbursement | period, department | Each claim, and approved totals by type | `leave.export` |
| 12 | Payroll summary | pay run | Per person: every earning and deduction, gross, net; totals | `payroll.export` + salary role |
| 13 | Social security | pay run | Per person: wage, employee and company rates and shares; totals | `payroll.export` + salary role |
| 14 | Salary changes | period, department | Each change: before, after, difference, reason, approval | `compensation.export` + salary role |

\* These sections appear only for a reader whom People allows to see them. Otherwise the file leaves them out and says that some data was withheld.

- **Salary rule (3 Dec) kept.** `withSalaryRule` removes `payroll.export` and `compensation.export` from any session without `work-salary-viewer`. So the pay reports, and the pay run picker, never appear for anyone without the salary role, including the HR manager.
- **Every figure is read from the API as the signed-in person.** There is no new endpoint, no new permission and no Identity change. The download route checks the report's export permission on the server before it reads anything.
- **The Excel writer is new and has no dependencies** (`apps/admin/src/reports/xlsx.ts`, `zip.ts`):
  - Text is always written as inline text, so a value like `=SUM(…)` can never run as a formula.
  - Money is written exactly from minor units, with 3 decimals for JOD.
  - The header row is frozen and has filters.
  - Arabic files open right to left, and "Munaxa" is never translated.
  - Checked with openpyxl and LibreOffice.
- **Limits** keep a download quick. Day-by-day reports cover up to 62 days. Other periods cover up to 1 year (joiners and salary changes up to 10 years). Per-person file reads stop at 1000 people. When a list hits a limit, the file says so.
- **Fix found on the way:** the job-name lookup asked for 200 jobs per page, but the API allows 100. Names therefore stopped after the first 100 jobs. It now reads pages of 100.

## 3. Checks

- Admin type check, ESLint, vitest (92 files, 1036 tests, 24 of them new) and the repository's standards, architecture, localization and dependency checks all pass. CI runs on the PR.
- The new tests cover:
  - the xlsx structure: no formulas, right to left, sheet names, CRC
  - the 14 reports, their permissions, and the same words in English and Arabic
  - the date, period, department and pay-run checks
  - exact payroll and social security totals against a stand-in API
  - a refused read gives a refusal, not an empty file
- The first CI run failed the 400-line file budget. Fixed by splitting files (`743b351`).

## 4. Security review

Done by an independent reviewer thread on `9ae3b77`: **0 Critical, 0 High, 0 Medium, 2 Low, 4 Info. Clear to merge once CI is green.**

| Finding | Action |
|---|---|
| L-1: another site could make a signed-in HR admin's browser start heavy report builds (it cannot read the file) | Fixed `c77415e`: downloads that a browser marks `cross-site` or `same-site` are refused |
| L-2: `leave.export` is checked only by the admin route, because Leave has no export endpoint | Comment added. The route check is on the server, and each leave read is still checked by the API |
| I-1: an export grant waiting on two-step verification shows "not allowed" | Left as is |
| I-2: headcount reads up to 1000 person files to count nationality | Left as is (capped) |
| I-3: the export gate is a convenience, because the same rows can be read on screens | By design |
| I-4: salary change amounts used the decimal format | Fixed `c77415e`: money format |

## 5. State

- munaxa-work#127 MERGED `4fc5ef4` (squash), all CI green on `c77415e`.
- Security review and re-review (0 open findings): platform#378 (merged), folder `2026-12-07-hr-reports-security-review/`.
- Not deployed, and Testing is off. The reports reach Testing at the next start with the normal Work admin image. No migration and no role reseed is needed.
