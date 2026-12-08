# Re-review: Work loans fixes (munaxa-work `bff38aa`, munaxa-identity `09b9ea1`)

- Date: 8 Dec 2026
- Result: **0 open.** M-1 and L-1 are fixed. I-1 (a loan in a different currency is skipped without a warning) is left as a follow-up.

## M-1 Loan figures bypass the salary-viewer rule: fixed

- `apps/api/src/identity/salary-permissions.ts` now has `PAY_MODULES = {compensation, payroll, loans}`.
  - Without `compensation.salary.read`, `loans.loan.read` and `loans.loan.manage` are dropped from the session.
  - `loans.loan.read-own` stays usable through the `-own` rule, so employees still see their own loans.
  - Service grants (payroll reading loan terms) are not affected.
- The salary-permissions spec lists both loans permissions and tests HR with and without the salary role, plus read-own.
- In identity#73 the HR administrator role text now names loans among what needs the salary viewer role, and `work-roles.json` is regenerated.

## L-1 Cancelling a loan races an open payroll run: fixed

- **Finalize side.** `finalizeRechecks` now ends with `loansNoLongerActive`:
  - It reads the run's loan lines with a tenant-filtered `loansOnRun` query.
  - It asks Loans for the active terms of those employments for the run's period. The `activeFor` query filters on `state = 'active'`.
  - It refuses with `loan_cancelled` when a loan on the run is no longer active, and with `loans_unavailable` when Loans cannot answer (fails closed).
- **Cancel side.** `cancel-loan` is now one transaction:
  - It first takes `pg_advisory_xact_lock(hashtext('payroll-finalize:<tenant>'))`. I checked that this is the same key `claimsPaidElsewhere` takes at the start of every finalize.
  - It then reads the loan, checks finalized repayments and cancels.
- **Result:** cancel and finalize for a tenant now run one after the other.
  - Cancel first: finalize waits, then sees the loan cancelled and refuses.
  - Finalize first: cancel waits, then sees the repayment and refuses with `loan_has_repayments`.
  - Under READ COMMITTED each side's cross-module read sees the other's committed change.
  - Neither cross-module read needs the lock, so the two cannot deadlock on it.
- **Tests:** finalize refuses a loan cancelled after calculation, and cancel takes the lock before reading repayments.
- **Reported by the building thread** (I did not re-run them): payroll 89 tests, loans 15 and the API suite with Postgres 1,425 pass.

The reviewer does not merge munaxa-work#132 or munaxa-identity#73.
