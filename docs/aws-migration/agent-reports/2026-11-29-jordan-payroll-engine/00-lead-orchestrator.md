# Jordan payroll tax and Social Security: research and Work engine

Date: 29 November 2026 · Requested by Tamer · Code: [munaxa-work PR #68](https://github.com/munaxa/munaxa-work/pull/68), merged as `f48e7c6` on 30 Nov 2026 (CI green) · Pack `jo` version `2026.11.29-1`

**Status.** The Jordan statutory pack is built and wired into Work payroll, **in the repository only**. Nothing was deployed, and no AWS, Testing, DNS or secret change was made.
- Work now calculates Social Security, income tax withholding and the national contribution for Jordanian entities, with an English and Arabic explanation on every line.
- **It must not be used to pay real employees until a Jordanian tax and SSC professional has signed off** the rules and the list in handbook section 25.

## Reading order

| File | Deliverables |
|---|---|
| [01-legal-handbook.md](01-legal-handbook.md) | 1. Legal Handbook (30 sections), including the eligibility matrix and the 5% / 5.5% explanation |
| [02-rules-matrices.md](02-rules-matrices.md) | 2. Income Tax Rules Matrix · 3. SSC Rules Matrix · 4. Exemption Eligibility Matrix · 5. Salary Component Tax/SSC Matrix (generated from the code) |
| [03-worked-examples.md](03-worked-examples.md) | 9. Twenty worked examples, with the hand calculation beside the engine's own trace |
| [04-engine-specification.md](04-engine-specification.md) | 6. Income Tax spec · 7. SSC spec · 8. Monthly Withholding spec · 10. Technical Architecture · 11. Engine Specification · 12. Test Suite · 14. Implementation Plan |
| [05-source-register.md](05-source-register.md) | 13. Official Source Register |
| This file | 15. Final Legal Compliance Audit (below) |

## Key findings

1. **[V] Withholding is monthly, not annualised.**
   - ISTD Instructions No. 2 of 2019 (official PDF) withhold on each month's pay above one twelfth of the annual exemptions.
   - They use their own monthly table: 416-dinar bands at 5/10/15/20%, 25% up to 83,333, then 30%.
   - A bonus is taxed in the month it is paid. The annual return settles the difference.
   - So no year-to-date figures are needed, which removes one of the three gaps in the 23 Nov readiness audit.
2. **[V] Private-sector SSC is 7.5% employee and 14.25% employer**, applied to the contribution wage capped at the ceiling (2026: JOD 3,733 [corroborated, SSC announcement 14 May 2026]). It is not applied to gross pay. The employer share is never deducted.
3. **[V] The 5.5% the owner saw is the 2014 employee old age rate.** It stepped up 0.25 points a year to 6.5% in 2018 (Law Art. 59). **No current 5% category was found.** A 5% deduction today needs the employee's SSC statement and the employer's registration category to explain it. No category was invented.
4. **[V] Marriage alone gives no exemption.** The JOD 9,000 dependants exemption needs supported dependants and a family status certificate. It is one amount however many dependants. Two supporters share it.
5. **[V] The national contribution is 1% above JOD 200,000 a year** (16,666 a month). It applies to employees but only above that threshold.
6. **[U] Not verified, so blocked by the engine:**
   - military and security services rates;
   - the small new firm incentive;
   - the current amount of the 2009 grandfathered ceiling.

## 15. Final legal compliance audit

| Non-negotiable rule from the brief | Met? | Evidence |
|---|---|---|
| 1. No fabricated legislation, rates or sources | Yes | Every rule cites a source in the register, and a test checks this. Every source was actually opened |
| 2. No blog as primary authority | Yes | Primary sources are ISTD, SSC and the Gazette-published instructions. Firms are used only for corroboration |
| 3. Outdated laws marked historical | Yes | `SSC_HISTORICAL`, 2019 exemption amounts, Law 26/2009 |
| 4. Married employees not assumed equal | Yes | Eligibility matrix; test "does not grant the dependants exemption for being married" |
| 5. 5% not assumed standard | Yes | Handbook sections 1 and 14 |
| 6. 7.5% not applied to every category | Yes | Public 6.5%; retirement-law 0; unverified categories block |
| 7. Components treated separately for tax and SSC | Yes | Component matrix; test |
| 8. Employer share not deducted | Yes | Tests in the pack, the payroll module and the API |
| 9. Progressive, not flat | Yes | Test with 25,000 → 3,750, plus every boundary ±1 |
| 10. Unverified rules not in production | Yes | `isApplicable` gate; blockers become payroll exceptions |
| 11. Usable handbook and specification | Yes | Files 01 to 05 |
| 12. Official sources cited | Yes | Source register |
| 13. Uncertain rules labelled | Yes | `status` on every rule; handbook section 25 |
| 14. Effective dates on all rules | Yes | `effectiveFrom`/`effectiveTo`; no-overlap test |
| 15. Traceable and auditable | Yes | Trace with rule id and article on every step; pack version on every line; finalized lines immutable |
| 16. Rules separate from code | Yes | `*-rules.ts` only; no rate anywhere else |
| 17. Understandable explanations | Yes | English and Arabic payslip explanation; FAQ |
| 18. Arabic legal terms | Yes | Handbook |
| 19. Law of the tax year | Yes | Rules selected by period date; 2025 versus 2026 ceiling test |
| 20. Items needing professional confirmation listed | Yes | Handbook section 25 (10 items) |

**Code checks (local):**
- 94 pack tests, 34 payroll domain tests (including 2 new) and 3 API tests pass.
- Type check, lint, check-standards, check-architecture and check-dependencies are clean.
- CI on PR #68 passed in full (Lint, Typecheck, Test, Build; Standards; Images; Mobile; Product isolation). Merged as `f48e7c6`. Merging publishes a `testing-f48e7c6` image only; nothing is deployed until a Testing pin change the owner approves.

**Limits that remain** (implementation plan, file 04 section H):
- Employee statutory profiles are not captured yet. Everyone gets the conservative default, the personal exemption only, so tax can be over-withheld but never under-withheld.
- **A 2027 ceiling rule must be added before January 2027 payroll.**
- End of service, filing exports and the payslip screen are not built yet.

## Before real payroll: confirm with a Jordanian professional, ISTD or SSC

1. Whether January to April 2026 contributions were due on the 3,733 ceiling announced in May.
2. The current amount of the 2009 grandfathered ceiling.
3. Military and security services rates.
4. The small new firm (Art. 5(D)) incentive.
5. Public-sector 2026 rates.
6. That the 2019 monthly table (as amended in 2021) is still current.
7. The tax and SSC treatment of expense reimbursements, car-use payments and medical cover.
8. Part-year residency.
9. End-of-service tax.
10. The cause of any current 5% deduction.
