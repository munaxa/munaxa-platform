# Security review: Work provident fund, site allowance and yearly tax (munaxa-work#154)

- Date: 12 Dec 2026
- Reviewed: munaxa-work#154 at `a66c8a0` (branch `claude/project-thread-ijcbxa`), ADR-0100
- Scope: provident fund tables `payroll_provident_fund` and `payroll_provident_member` (migration `20261212200000_payroll_provident_fund`, new column `payroll_input_snapshot.provident_facts`); `GET/PUT /payroll/provident-fund` and `PUT /payroll/employments/{id}/provident-fund`; the provident deduction line and journal lines; admin "Add an allowance" with the new class `jo.site_allowance` (outside Social Security); Jordan monthly income tax and national contribution switched to the yearly brackets ÷ 12.
- Checked: authorization and tenant isolation, salary data exposure, money correctness (fils rounding, SSC base, double counting, finalize and reversal), audit trail, migration safety.
- Result: **0 Critical, 0 High, 0 Medium, 4 Low, 6 Info.** Findings sent to the building thread; all 4 fixed in `3098355`, see `01-re-review.md` (0 open). The reviewer does not merge work#154.

## Findings

### L-1 The payroll cost report leaves out the company's provident fund share (Low)

The journal now debits the company's share (`employer_provident_fund`), but the Excel "Payroll cost by department" report (`apps/admin/src/reports/cost-report.ts`) still counts cost as gross pay plus the employer's Social Security share only (`employerShareOf` in `reports/pay-history.ts`). For a company with a fund, the report shows a lower cost than the journal. The Payroll Overview "employer share" tile has the same gap.

Fix asked: add the provident line's `detail.provident.employerContributionMinor` to the employer cost in the cost report (and show it in the Overview), with a test.

### L-2 A change to the fund after calculation is not noticed before finalize (Low)

A run copies the fund terms and the membership into its snapshot when it is calculated. Reconciliation (`reconciliation.use-case.ts`) only compares Compensation, Attendance, Leave and Employment, and `finalizeRechecks` only rechecks overtime and loans. So this can happen:

1. A run is calculated with a 2% provident deduction for employee A.
2. HR records that A left the fund last month (or changes the percentage).
3. The run is approved and finalized with the old deduction.

The employee is over- or under-deducted until a reversal. This is the same shape as loans L-1 (8 Dec), which was fixed with a finalize recheck.

Fix asked: at finalize (under the existing per-tenant lock), compare the current `providentFactsFor` result per employment with the snapshot's `fundVersion` and `memberVersion`, and refuse with a clear reason (for example `provident_fund_changed`) so the run is recalculated. Alternatively, mark the run stale through reconciliation.

### L-3 "Latest version wins" can drop dated history (Low)

`providentFactsFor` picks the terms with the **highest version** among those effective on or before the period's last day, and the **latest membership version** only.

- Terms: v1 2% from 1 Jan, v2 3% from 1 Jul, then v3 2.5% from 1 Jan recorded to correct v1. A July run now uses v3 (2.5%) and v2 is silently lost.
- Membership: joined Jan, left March (v2), rejoined June (v3 with only the new joining date). A correction run for February (after a reversal) no longer sees the employee in the fund.

Finalized runs are not affected (their snapshot is frozen). Correction runs and runs recalculated after the change are.

Fix asked: pick terms by the latest `effectiveFrom` on or before the period end (version only breaks ties), and choose the membership version whose dates cover the period instead of only the newest; or refuse a save that would hide an earlier dated version. Add tests for both examples.

### L-4 Fund changes are not in the pay audit report (Low)

Every save is an immutable row with `recorded_by` and `recorded_at`, which is a good trail. But the "Pay audit" Excel report (who changed pay, who decided runs) reads compensation changes and runs only. A change to the fund percentages or to who is in the fund changes pay, so an auditor using that report will not see it.

Fix asked: add fund terms and membership versions (who, when, what) to the pay audit report.

### Info

- I-1 **Authorization holds.** All three endpoints need `payroll.manage`. The salary rule (`salary-permissions.ts`) treats every `payroll.*` permission as salary-bearing, so nobody without `compensation.salary.read` can read or change the fund. The admin screen loads the fund only for holders of `payroll.manage`; the employee portal and app only show the person's own payslip line.
- I-2 **Tenant isolation holds.** Both tables are under forced row-level security (`app_protect_table`), every query filters on `transaction.tenantId`, and the unique indexes are per tenant. The membership command does not check that the employment exists in the tenant (same as bank accounts); a wrong id only creates an unused row in the caller's own tenant.
- I-3 **Money checks hold.** Shares are integer basis points (0 to 10,000) checked in the DTO, the use case and the database; amounts are half-up to the fils on bigint minor units; the base is this month's recurring earning lines (basic only, or all fixed pay), per currency block. The line is a `benefit` deduction before loans; the existing net-pay guard raises `net_would_be_negative` rather than paying below zero. The journal stays balanced: the employee share is not also counted in "other deductions" (`liabilitiesOf` skips provident lines), the company share is debited once and both shares are credited once to the provident payable. The accountant's slip is reproduced to the fils (net 1,830.481).
- I-4 **Yearly tax.** Monthly pay × 12 minus the year's exemptions, rounded down to the dinar, Art. 11 brackets, ÷ 12 rounded to the fils. This is the same progressive effect as the old monthly table (a bonus month is still taxed as if paid every month), only with the law's exact bands, so no new risk. The old monthly rules stay as reference and are no longer applied.
- I-5 **Site allowance outside SSC.** Any admin who may set up compensation components can now create an allowance excluded from the Social Security wage. Whether a given allowance really fails the "general and continuous" test is a legal call; the class text says so, and the accountant should confirm before customers use it.
- I-6 **Migration is safe.** Two new tables, a nullable `jsonb` column on `payroll_input_snapshot` (no rewrite, no lock beyond a brief `ALTER`), an immutability trigger refusing update and delete, check constraints matching the code. The read-only preview reads no fund facts, so a preview can show a slightly higher net than the run (display only).

## What was checked

- `packages/modules/payroll/src/api/provident-fund.controller.ts`, `provident-fund.dto.ts`
- `application/provident-fund.use-case.ts`, `snapshot-capture.ts`, `finalization.use-case.ts`, `reconciliation.use-case.ts`, `overtime-paid-check.ts`
- `domain/provident-fund.ts`, `payroll-calculation.ts`, `payroll-outputs.ts`, `loan-deductions.ts`, `payroll-snapshot.ts`
- `infrastructure/provident-fund.repository.ts`, `snapshot.repository.ts`, `run-rows.ts`
- `prisma/migrations/20261212200000_payroll_provident_fund/migration.sql`, `schema.prisma`
- `packages/country-packs/src/jordan/income-tax.ts`, `income-tax-rules.ts`, `components.ts`
- `apps/admin/src/payroll/provident-*.ts(x)`, `compensation/allowance-form.tsx`, `reports/cost-report.ts`, `reports/pay-audit-report.ts`, `reports/pay-history.ts`
- `apps/api/src/identity/salary-permissions.ts`
