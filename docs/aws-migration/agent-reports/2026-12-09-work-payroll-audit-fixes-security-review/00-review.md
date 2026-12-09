# Security review: Work payroll fixes from the independent audit (munaxa-work#144)

- Date: 9 Dec 2026
- Reviewed: munaxa-work#144, branch `claude/project-thread-41v2c4`, head `51295dd` (commits `948a7dc` and `51295dd`; the second only moves the review store port to its own file).
- Source of the fixes: the read-only independent payroll audit of 9 Dec 2026 (findings 1, 2, 3/11, 5, 6, N-1, N-2, N-4, N-5, N-6).
- Scope: new `GET /payroll/runs/{id}/review`; `reviewDigest` check on approval; the reversal run written already finalized and data migration `20261209200000_payroll_pay_once_review`; the `period_already_paid` checks at calculation and inside the finalize lock; the Jordan profile parser for the new SSC fields (`contributionWages`, `carUseSscAmountMinor`, `insuredBefore20100501`); currency and missing-profile blockers; payroll correctness regressions. ADR-0098, admin review list and tick.
- Result: **0 Critical, 0 High, 0 Medium, 4 Low, 5 Info. Nothing blocks merge.** The Lows are handed to the building thread. The reviewer did not change or merge work#144.

## How it was checked

- Read the whole diff (61 files) against `main` and the code it touches (calculation, decision, finalization, reversal, the Postgres query, the Jordan pack, admin actions and run page).
- Unit tests on a local copy of the branch: `@work/country-packs` 141 passed, `@work/payroll` 103 passed (39 database tests skip locally; CI runs them against PostgreSQL).
- Applied every migration up to `20261208…` to a local PostgreSQL 16, seeded four old-style reversal runs, then applied `20261209200000`: a draft with no results became `finalized`; a `calculating` one with no results became `finalized`; a `calculated` one with a result became `failed` (`reversal_record_was_calculated`); a `finalized` one with a result was left alone (see L-2). The new decision columns and their check constraint were added.
- Searched every caller of `payroll.approve` (only the admin run page; no app, inbox or script approves runs) and every place that treats `status = 'finalized'` as "paid".
- Checked who can call the new read: the `work-payroll-approver` role holds `work:payroll:read-result`, so an approver can see the list they must acknowledge.

## What holds

- **Review read** `GET /payroll/runs/{id}/review`: `ParseUUIDPipe` on the id; behind `payroll.read-result` (the same right, and the same salary-role rule, as every payslip read); the run is looked up first (404 for another tenant's run), and the SQL filters `tenant_id = $1` on top of row-level security. It returns result id, employment id and review codes only: no amounts. Codes are read only from `detail.statutory.warnings` when that is a JSON array, so an odd line cannot break the query.
- **Approval check**: the digest is recomputed on the server, inside the same transaction as the approval, from the lines in the database. A missing or out-of-date digest is refused with `review_not_acknowledged`. A run with nothing to review needs no digest. The decision row keeps the digest and the count; a database check keeps both empty or both set with count > 0. The admin form also requires the tick before it sends anything. An approved run cannot be recalculated (it is "already open"), so the acknowledged list cannot change between approval and finalize.
- **Pay a month once**: "Calculate" on a period with a standing finalized run is refused (`period_already_paid`) and opens nothing. A new run is a `correction` only after the finalized run was reversed. Finalize repeats the check **after** the per-tenant advisory lock, so a run opened before another one finalized still cannot pay the month twice. Transactions are READ COMMITTED (no other level is set anywhere), so the check sees the other run's commit once it holds the lock.
- **Reversal**: the reversal record is written `finalized` with no results. The domain refuses to calculate, finalize or reverse it (`run_is_reversal`), the calculation path refuses it by id and skips it when looking for the period's open run, and the admin offers no buttons for it. It no longer takes the period's single open slot (`payroll_run_active_idx` covers only open statuses). The one-reversal-per-run index still holds.
- **Jordan blockers**: a pay block in any currency other than JOD with 3 decimals is now an exception (`jo_currency_not_supported`), not "no statutory rules". An employee with no `JO` profile is an exception (`jo_statutory_profile_missing`), not a resident by default. Both carry English and Arabic messages.
- **Profile parser**: unknown keys refused at each level (also inside each year row); at most 60 year rows; each year a whole number from 1980 to 2100, never twice; amounts must match the existing fils pattern (JOD 10 million at most) before `BigInt`; the new flags must be booleans. A profile that no longer parses is still blocked, never defaulted. The admin form applies the same limits (60 rows, year range, duplicate year, amount format).
- **SSC arithmetic**: the minimum-wage floor is applied before the ceiling and never to a zero wage; the shown contribution wage is the floored and capped one (what the SSC report reads); the 5,000 ceiling for people insured before 1/5/2010 is used only while it is above the general ceiling and each such line is flagged for review; the "frozen wage above 5,000" case still blocks. The year wage is used only for its own year.

## Findings

### L-1 An allowance that stopped after January lowers the SSC wage without a review flag (Low)

With no wage recorded for the year, `sscWageOf` derives the wage from the fixed pay in force this month. It flags `ssc_wage_changed_since_january` only when a component **in force now** has an `effectiveFrom` later than January (or the joining month). A component that ended after January (for example a transport allowance stopped in June) is simply missing from this month's list, so the derived wage drops, SSC is under-deducted for the rest of the year, and only the `info` code `ssc_wage_derived` is written, which never reaches the review list. Ask: also flag when a component that was in force on 1 January (or in the joining month) is no longer in force, or compare the derived wage with January's run and flag any difference.

### L-2 An old reversal that was already calculated and finalized is left looking harmless (Low)

The migration fixes open reversal runs, but a reversal run that was already calculated **and finalized** before this change (the N-2 second payment that actually happened) keeps status `finalized` with results. `paysThePeriod` ignores every run of kind `reversal`, so such a period looks unpaid: "Calculate" would open a correction and pay the month a third time, while the pay history report counts the reversal's results as paid. This only exists if somebody reversed and then recalculated a run before the fix, which is possible only in Testing. Ask: before the next Testing start, check `select id from payroll_run where run_kind = 'reversal' and status = 'finalized' and result_count > 0`; and either make `paysThePeriod` count a reversal run that has results, or have the migration mark such rows so they show for review.

### L-3 A Social Security wage recorded before today is ignored, not moved to its year (Low)

`reportedContributionWageMinor` (no year) is now ignored and the wage is derived instead, with the review code `ssc_reported_wage_no_year`. Every such value was recorded in 2026 (the feature is weeks old) and was meant as the 2026 January wage, so for the December 2026 payroll the correct figure is dropped and a derived one used. The review code makes it visible, but HR must retype it, and the form no longer shows the old value. Ask: either read an undated value as the wage for the year it was recorded (the profile's effective year), or show it on the form so HR can copy it into a year row.

### L-4 The home page counts a reversal as a finalized payroll (Low)

`finalizedThisMonth` (`output.repository.ts` and the in-memory twin) counts every run with status `finalized`. A reversal record is now written `finalized`, so reversing a run adds one to "Finalized this month" on the admin home card. Cosmetic. Ask: add `and run_kind <> 'reversal'`.

### Info

- **I-1 The acknowledgement proves the list did not change, not that a person read it.** The digest is an unkeyed 32-bit FNV-1a over employment and codes, not tied to the run id, and anyone allowed to approve can read it. That is the intended design (ADR-0098) and the decision row keeps digest and count as evidence. No change asked.
- **I-2 The review list has no limit.** One row per flagged person in a single answer and one page. Fine for current sizes; for runs with thousands of flagged people, group by code or page it.
- **I-3 Every employee without a Jordan profile now stops the run.** This is the audit's ask, but the Testing demo company has people without profiles. Record profiles (or load them with the demo loader) before the next payroll test, or every payslip will be an exception.
- **I-4 A correction after a reversal pays everyone in full again,** and the reversed run's bank transfer list can still be downloaded (only a "not final" note). Safe only if the reversed run's bank file was never sent. The real fix is the payment states from audit finding 9 (not in this PR).
- **I-5 Not fixed in this PR (not picked by the owner):** reversed payslips still shown to employees (audit N-3); bank step ticked at finalize and payslip "Transferred" wording (finding 9); Overview showing one currency (finding 8). The currency blocker makes finding 8 rarer for Jordan groups.

## CI

See the PR checks for `51295dd`; the result at the time of the final message is recorded in the thread's final message and in the index line.
