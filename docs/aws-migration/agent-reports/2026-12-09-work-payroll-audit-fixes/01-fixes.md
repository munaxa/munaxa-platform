# Work payroll audit fixes: "Top 5 plus Social Security"

- Date: 9 December 2026
- Asked by: Tamer, 20:36 UTC, decision card "Top 5 plus Social Security", after the read-only audit in `00-independent-payroll-audit.md`.
- Code: `munaxa/munaxa-work` PR #144, MERGED as `216e782` (squash), ADR-0098 "Payroll pays a month once and shows what to review", migration `20261209200000_payroll_pay_once_review`, Jordan pack version `2026.12.09-1`.
- Security review: `../2026-12-09-work-payroll-audit-fixes-security-review/` (0 Critical, 0 High, 0 Medium; 4 Low, 5 Info). L-2, L-3 and L-4 fixed in `9bdd6cb`; L-1 accepted as a residual (below).
- Not deployed. Testing stays off.

## What was fixed

| Audit item | Fix |
|---|---|
| N-1 (High): Calculate after finalize made a second full payroll | A month that already has a finalized run that pays it is refused with `period_already_paid`, both at Calculate and again at finalize (inside the existing payroll advisory lock). A correction run is only possible after the paid run is reversed. |
| N-2 (High): the reversal run was a draft that the next Calculate paid in full | A reversal is now written directly as a finalized record with no lines (`recordReversal`). Calculate, finalize and reverse refuse a reversal run (`run_is_reversal`); being finalized already, it cannot be approved. The migration closes any open reversal runs already in a database: empty ones become finalized, any that were calculated become failed (`reversal_record_was_calculated`). The admin page shows no actions for a reversal run, and the Overview and "finalized this month" count ignore it. A reversal that somehow holds results still counts as paying the month (review L-2). |
| 1: pay in USD for a Jordan employee gave zero SSC and tax | The Jordan pack blocks the employee with `jo_currency_not_supported` (shows the currency). Nothing is paid until the pay is in JOD. |
| 2: a missing statutory profile silently used "resident Jordanian" | The pack blocks the employee with `jo_statutory_profile_missing`. HR must record the payroll profile first. The default profile is kept for tests only. |
| 11: warnings only on one payslip; jo_* codes shown as raw keys | New run-level review list (`GET /api/v1/payroll/runs/{id}/review`): every review warning from every payslip in the run. When the list is not empty, approval requires the reviewer to tick "I have checked these points"; the server checks a digest of the list (`review_not_acknowledged` otherwise) and stores the digest and count on the approval decision, so the audit trail shows what was acknowledged. Blocking jo_* exceptions now show their English or Arabic message instead of the key. |
| SSC: January wage had no year | The reported Social Security wage is recorded per year (`contributionWages`, Coverage Bylaw 14/2015 Art. 14). A figure is used only for its own year. An old undated figure is ignored with a review note, and the admin form offers it as the 2026 row so HR can save it with its year (review L-3). |
| SSC: no minimum-wage floor | The contribution wage is raised to the minimum wage (290 JOD) with a review note `ssc_wage_raised_to_minimum` (Art. 14(c)(1)). A zero wage is left at zero. |
| SSC: car use | When the employee has a company car, HR records the transport amount that counts for SSC (the peers' transport allowance, Art. 11(B)); without it the employee is blocked (`ssc_car_use_amount_missing`). |
| SSC: insured before 1/5/2010 | New profile tick "insured before 1 May 2010". Such a person's wage is capped at 5,000 JOD when above it (Art. 14(d)(1)), with a review note. |
| SSC: wage derived from pay | When HR has not recorded the year's wage, the pack derives it and gives a review note if pay changed after January (or after the joining month). |

## What is still open

- **Review L-1 (Low, accepted):** an allowance that ended after January is not seen when the pack derives the wage, because payroll only receives pay components that overlap the month being paid. Fixing it needs a change across the compensation and payroll modules. Recording the year's wage on the profile avoids it. The note `ssc_wage_derived` is info level and is not shown to anyone, so it does not remind HR; a cheap follow-up is to raise it to a review point so every employee without a recorded year wage appears on the review list. Offered to the owner.
- **Audit items not in this batch** (owner picked "Top 5 plus Social Security"): N-3, 8 (Overview shows only the first currency), 9 (bank step ticked at finalize; payslip says "Transferred" on the planned date), and the partial items 4 to 7.
- **Before the next Testing start:** every Jordan employee needs a payroll profile (otherwise they are blocked), and the year wage should be saved per year. The reviewer suggests checking Testing for `select id from payroll_run where run_kind='reversal' and status='finalized' and result_count>0` after the migration; the migration already fails calculated reversals, so this should return nothing.
- An accountant's sign-off is still needed before real payroll.

## Checks

Locally before merge: payroll module 143 tests (with PostgreSQL 16), Jordan pack 141, admin 1,097, API 1,448 (with PostgreSQL), typecheck and lint across 87 tasks, standards, architecture, localization, dependency and migration safety checks. CI on PR #144 at `543e1c2`: all 5 checks success (the first run failed only because `docs/api/openapi.json` had not been regenerated; fixed in `543e1c2`).
