# Re-review: Work payroll audit fixes (munaxa-work#144 at `9bdd6cb`)

- Date: 9 Dec 2026
- Reviewed: commit `9bdd6cb` "fix(payroll): security review lows L-2, L-3, L-4" on top of `51295dd`.
- Result: **0 Critical, 0 High, 0 Medium. L-2, L-3, L-4 fixed. L-1 accepted as a residual (owner follow-up), with one correction below.** Nothing blocks merge. The reviewer did not merge work#144.

## Checked

- Payroll tests against a local PostgreSQL 16 with every migration applied: 20 files, **143 passed** (including the 3 new database tests for pay once and review). Country pack: 141 passed.

## Findings

| ID | Status | Evidence |
|---|---|---|
| L-1 allowance ended after January not flagged | **Accepted residual** | The payroll snapshot only carries components that overlap the period, so payroll cannot see an allowance that already ended; detecting it needs a change across Compensation and Payroll, which the building thread will offer the owner. Recording the year's wage (`contributionWages`) avoids it. **Correction:** the building thread said the `ssc_wage_derived` note reminds HR. It does not: it is `info`, and `country-rule-port.ts:224` drops every `info` warning before it is stored, so nobody sees it. Until the follow-up, the only guard is HR recording the year's wage. A cheap option for the owner: raise `ssc_wage_derived` to `review`, so every employee without a wage for the year shows on the review list. |
| L-2 old paid reversal looked harmless | **Fixed** | `paysThePeriod` now counts a finalized reversal run that holds results (`resultCount > 0`), so Calculate and Finalize refuse `period_already_paid` for that month. Such a period cannot be corrected by the app afterwards (a reversal cannot be reversed); that is the safe side, and it can only exist in Testing. |
| L-3 undated SSC wage ignored | **Fixed** | The admin payroll profile page offers the old undated figure as the 2026 row (`legacyRow`), unless 2026 already has a row, followed by the empty row. Payroll still ignores the undated figure until HR saves it with its year; until then the line carries `ssc_reported_wage_no_year` for review. |
| L-4 home card counted reversals | **Fixed** | `finalized_this_month` excludes `run_kind = 'reversal'` in the Postgres query and the in-memory store. |

Info items I-1 to I-5 from `00-review.md` are unchanged.
