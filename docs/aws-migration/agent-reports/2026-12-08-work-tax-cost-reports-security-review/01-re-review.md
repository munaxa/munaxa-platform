# Re-review: munaxa-work#129 at `791ba6d`

- Date: 8 December 2026
- Change reviewed: `d7f97ad..791ba6d` (18 files). This fix adds one API read, so the PR is no longer admin-only.

## Result: 0 Critical, 0 High, 0 Medium, 0 Low open

| Finding | Status | Evidence |
|---|---|---|
| L-1 currencies added together, months double-counted | **Fixed** | Tax lists key by employment and currency, cost cells by department, month and currency; every row carries a currency column and is formatted with its own exponent; totals are per currency (named when more than one). `months` is a set of `monthOf(period)`, so a correction run or a second currency counts once. New tests in `tax-cost-reports.test.ts`. |
| L-2 one API call per payslip, rate limit | **Fixed** | New `GET /api/v1/payroll/runs/:id/deductions` returns a page (max 200) of a run's results with their deduction lines in two SQL reads. The yearly reports, the cost report and the per-run reports use it, so a year is about one request per 200 people per run. A failed later page now marks the file cut (closes I-2). |

## The new endpoint

`PayrollRunDeductionsController` -> query `payroll.run-deductions`. Checked against the existing `payroll.results` and `payroll.deductions` reads it replaces:

- Permission `payroll.read-result`, the same as both reads it combines; salary-bearing, so the salary role is needed. Nothing new is opened.
- Run id `ParseUUIDPipe`; `page`/`size` through the shared `paged()` bounds and the handler's `bounded()` (1 to 200).
- `deductions.forResults` filters `tenant_id = $1 and payroll_result_id = any($2::uuid[]) and deleted_at is null` with parameters only, and row-level security still applies; the id list is the page's own result ids (at most 200). The Postgres API spec checks that tenant B gets nothing on the new route.
- Response shapes are the existing `resultView` and `deductionView`.

Info items I-1 and I-3 from [00](00-review.md) stay as recorded. Merge of work#129 is for the building thread once its CI is green; the reviewer does not merge it.
