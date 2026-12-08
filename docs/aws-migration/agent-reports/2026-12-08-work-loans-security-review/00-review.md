# Security review: Work loans and salary advances (munaxa-work#132, munaxa-identity#73)

- Date: 8 Dec 2026
- Reviewed: munaxa-work#132 at `0c8506d` (commits `6a7a41f`, `0c8506d`), munaxa-identity#73 at `cf6bc71`
- Scope: new `@work/loans` module (record, cancel, list, read, my loans), payroll loan deductions with the Labour Law Art. 47(a) 10% cap, migration `20261208160000_loans`, admin `/loans`, employee portal `/pay`, app Pay tab, role rights in identity#73, ADR-0095.
- Result: **0 Critical, 0 High, 1 Medium, 1 Low, 4 Info.** Fixes handed to the building thread; the re-review follows in `01-re-review.md`. The reviewer does not merge work#132.

## Findings

### M-1 Loan figures bypass the salary-viewer rule (Medium)

The salary rule (`apps/api/src/identity/salary-permissions.ts`, ADR-0088, owner decision 3 Dec) drops every permission of the `compensation` and `payroll` modules unless the session also holds `compensation.salary.read`. Loans is a separate module, so `loans.loan.read` and `loans.loan.manage` are not covered. identity#73 gives both to the HR administrator role, whose text says it sees pay only with the salary role.

`LoanView` returns each month's repayment. When the Art. 47(a) cap applies, a repayment is exactly 10% of that month's gross pay, and the `loan_reduced_to_net_pay` reason shows that net pay limited it. An HR administrator without the salary role can therefore work out pay. The repayments come through the `LoansRepaymentSource` service grant (`payroll.read-result`), which reads payroll results for anyone holding `loans.loan.read`.

Fix asked: add `loans` to the salary-bearing modules. `loans.loan.read-own` stays exempt through the `-own` rule, and service grants are unaffected. Also update the HR administrator role text, ADR-0095 and the tests.

### L-1 Cancelling a loan races an open payroll run (Low)

`loans.cancel-loan` refuses only when a **finalized** run already took a repayment. `payroll.finalize` does not read the loan's state again: `loansMovedSinceCapture` only compares repaid sums. So this can happen:

1. A run is calculated with an instalment for loan X.
2. HR cancels X, which is allowed because nothing is finalized yet.
3. The run finalizes and deducts the instalment for a cancelled loan.

The same thing can happen when cancel and finalize run at the same moment. The employee is under-paid until a reversal.

Fix asked:
- Finalize asks `loans.payroll-terms` for the run's loans and refuses when one is no longer active.
- Cancel takes the same per-tenant advisory lock as finalize before it checks repayments, so the two run one after the other.

### Info

- I-1 A loan in a currency other than the pay currency is skipped without a warning (`loan-deductions.ts:53`). A review warning would help HR.
- I-2 Tenant isolation holds:
  - Every loan query filters on `tenant_id`, and the `loan` table is under RLS (`app_protect_table`).
  - Payroll's repayment SQL joins on tenant and counts only finalized, unreversed runs.
- I-3 The service grants are bounded:
  - Payroll reads loan terms with `loans.read` only, in pages of at most 500 validated UUIDs.
  - Loans reads repayments with `payroll.read-result` only, at most 200 ids.
  - The employment check returns a yes/no answer only.
  - `Asking` cannot send commands.
- I-4 Other checks hold:
  - Employees see only their own loans. `loans.my-loans` takes the employment from the session membership and has no id parameter.
  - A trigger keeps loan terms unchangeable and keeps a cancelled loan cancelled.
  - The finalize recheck runs under the per-tenant lock taken by the overtime check.
  - Request bodies are whitelisted, and list page and size are clamped.
  - The `loans` permissions need two-step verification.
