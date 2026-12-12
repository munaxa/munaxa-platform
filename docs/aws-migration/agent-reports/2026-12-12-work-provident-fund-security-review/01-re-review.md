# Re-review: Work provident fund fixes (munaxa-work#154 at `3098355`)

- Date: 12 Dec 2026
- Reviewed: commit `3098355` ("Provident fund: security review fixes L-1 to L-4") on top of `a66c8a0`
- Result: **all 4 Lows fixed, 0 open.** No new findings above Info.

| Finding | Status | What changed |
| --- | --- | --- |
| L-1 cost report leaves out the company's fund share | Fixed | `reports/pay-history.ts` adds `employerProvidentOf` and `employerCostOf` (Social Security + provident company share); the payroll cost report uses `employerCostOf`; Payroll Overview shows "Provident fund, company share". Test in `tax-cost-reports.test.ts`. |
| L-2 fund change after calculation not caught at finalize | Fixed | `application/provident-recheck.ts` `providentFundChanged` runs in finalize right after `finalizeRechecks` (same transaction, after the per-tenant lock), recomputes the facts from the full history and refuses `provident_fund_changed` when any employment's `fundVersion` or `memberVersion` differs from its snapshot (both ways: added, removed or changed). Test in `payroll-provident-changes.test.ts`. |
| L-3 latest version hides dated history | Fixed | `application/provident-facts.ts`: terms = latest `effectiveFrom` on or before the period end, higher version breaks a tie; membership read from the whole history (`membershipHistory`), the newest version stands from its joining date and an older one applies only as a finished stay that ended before the newer one began. Snapshot capture and the finalize recheck use the same function. Checked by hand: the v1/v2/v3 terms example gives 3% for July and 2.5% for March; joined Jan, left Mar, rejoined Jun gives the Jan to Mar stay for February; a correction of an open membership replaces it. Tests for both. |
| L-4 fund changes missing from pay audit | Fixed | `GET /payroll/provident-fund` adds `memberChanges` (every membership version, newest first, at most 1,000, still `payroll.manage` behind the salary role); `reports/provident-audit.ts` adds a "Provident fund" sheet (terms and membership changes in the report dates, who recorded, when, filtered by `employmentInScope`), and shows an empty sheet with a note when the reader cannot read the fund. Tests in `pay-audit.test.ts`. |

## Info

- I-7 A fund change that commits at the same moment as a finalize is not serialized with it (recording a change does not take the finalize lock). The result is the same as a change made just after finalize: it applies from the next calculation. Accepted, no action.
- New queries filter on `tenant_id` and stay under forced row-level security; the new view fields carry no pay amounts.
- Builder's local checks: payroll 159/159, API payroll 65/65 (PostgreSQL), admin reports + payroll 175/175, typecheck + lint 87/87. CI was running on `3098355` at the time of this re-review.

## Second commit: `d1678bd` (13th salary setting, tax kept to the fils, admin build fix)

Reviewed on request of the building thread. **No new findings above Info; 0 open.**

- **13th/14th salary setting.** New column `payroll_group.extra_salaries_per_year` (smallint, default 0, check 0 to 12; migration `20261212210000` is an `ADD COLUMN ... DEFAULT` plus a check, safe on existing rows). Changed only through the existing `payroll.amend-group` command (`payroll.manage`, behind the salary role, `expectedVersion` required, DTO 0 to 12, domain check `extra_salaries_invalid`) via `PATCH /payroll/groups/{id}/extra-salaries`. The admin server action only forwards the form; the API checks value and version.
- **Money.** The Jordan pack adds basic × extra ÷ 12 (half-up to the fils, integer arithmetic) to a Social Security wage it **derives** from this month's pay; a year wage recorded on the payroll profile still wins, and the minimum-wage floor and ceiling are applied afterwards as before. The trace shows rule `JO-SSC-034` with the figures, so a payslip explains itself.
- **Tax.** The yearly taxable income is no longer rounded down to the dinar before the brackets (to match the accountant's slips). The effect is at most a few fils a month; the trace text was updated to match. Whether the annual return needs the dinar rounding is for the accountant (Info).
- I-8 A change to a pay group setting (this one, like the existing overtime base and rounding settings) after a run is calculated is not rechecked at finalize. Pre-existing pattern, not introduced here; noted for a later hardening pass.
- `ALLOWANCE_TREATMENTS` moved out of the `'use server'` file: build fix only, no behaviour change.
