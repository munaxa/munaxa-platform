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
