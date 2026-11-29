# 04. Calculation specifications, architecture, test suite and implementation plan

This document covers deliverables 6, 7, 8, 10, 11, 12 and 14. The code is in munaxa-work PR #68, in `packages/country-packs/src/` (the pack) and `packages/modules/payroll/src/domain/` (the seam).

## A. Technical architecture

```
Compensation snapshot ──► Payroll calculateEmployment ──► CountryRulePort.apply(input)
                                                           │  (jordanCountryRules, apps/api composition)
                                                           ▼
                                       calculateJordanPayslip (pure, no I/O)
                                       ├─ classifyComponent      components.ts
                                       ├─ exemptionsFor          exemptions.ts
                                       ├─ socialSecurity         social-security.ts
                                       └─ monthlyWithholding     income-tax.ts
                                                 ▲
                         rules as data: income-tax-rules.ts, ssc-rules.ts, sources.ts
                                                           │
             lines (statutory, priority 10/11/12) + StatutoryLineDetail, or blockers ──► payroll exceptions
```

The design decisions:

1. **Rules are data.** Each rule is a `Rule<T>` with `ruleId`, `effectiveFrom`/`effectiveTo`, `citations`, `status`, `confidence`, `requiresDocumentation`, `configurable` and `notes`. `ruleInForce(rules, date)` picks the row in force on a date, and the tests prove that rows of a set never overlap.
2. **The verification gate.** `isApplicable(status)` is true only for `verified` and `corroborated`. Any other status produces a **blocking** warning and no figure.
3. **Pure functions.** There is no I/O, clock or randomness. Money is `bigint` fils and rates are basis points. `percentOf` rounds half up to the fils, and `floorTo` rounds taxable income down to the dinar.
4. **A structural port.** The pack declares its own copy of the port types, so `@work/country-packs` does not depend on `@work/payroll`. A compile-time test in the API proves `jordanCountryRules()` satisfies `CountryRulePort`.
5. **Blockers.** These are new in the payroll module. `CountryRuleOutput.blockers` become payroll exceptions (code `jo_<warning>`). The employee gets no result, so the run cannot be finalized until the cause is fixed. A partial payslip is never produced.
6. **The audit trail.** Every statutory line's `detail.statutory` carries:
   - `packId`, `packVersion` and `ruleIds`;
   - `explanationEn` and `explanationAr`;
   - the warnings;
   - the contribution wage, the employee and employer rates, and `employerContributionMinor`.

   Finalized lines are immutable (ADR-0066), so the trace is preserved with the result.
7. **Rule change approval.** A rule change is a code change to the rules files, so it goes through PR review and CI. The pack version is stamped on every line, so any payslip can be traced to the rule set that produced it.
8. **A deviation from 12A AD-006.** The pack uses data and pure functions instead of the kernel rule engine, because the port is synchronous and the kernel engine is unused by any module. The rule rows have the same shape the kernel engine would need, so the pack can move onto it later without touching the rules.

## B. Calculation engine specification

### Inputs

| Field | Source today | Field in the code |
|---|---|---|
| Employee id | Payroll snapshot | `employmentId` |
| Period | Payroll period | `periodStart`, `periodEnd` |
| Paid components and treatment code | Compensation (recurring + one-time, after proration) | `paid[]` with `payrollTreatmentCode` |
| Full-month recurring components | Compensation | `recurring[]` (SSC wage when no January wage is reported) |
| Unpaid-leave deductions | Payroll deductions | `payReductionsMinor` |
| Residency, nationality | **Profile** | `residency`, `nationality` |
| Family status certificate filed | **Profile** | `familyStatusCertificateFiled` |
| Claims dependants exemption, share | **Profile** | `claimsDependantsExemption`, `dependantsShareBasisPoints`, `dependantsResideInJordan` |
| Documented costs (taxpayer, spouse, children) | **Profile** | `documentedCosts` |
| Certified disabilities, full exemption | **Profile** | `certifiedDisabilityPersons`, `fullyExemptDisability` |
| SSC category, hazardous, January wage, 2009 grandfathering | **Profile** | `ssc.*` |

Profile fields come from `jordanCountryRules({ profileFor })`. Until Work captures them, every employee gets `DEFAULT_PROFILE`: resident, private sector, personal exemption only. This can over-withhold but never under-withhold.

Fields from the brief that are **not** inputs, and why:
- **Marital status, breadwinner, spouse income.** The law turns on support and the certificate, not on these labels. They are captured as support claims and shares instead.
- **Previous withholding and annual projection.** The withholding method is monthly and not cumulative.
- **Employment start and end.** Covered by proration in Payroll, and by the full-month rule for SSC.

### Outputs (`JordanPayslip`)

The payslip carries:
- `grossMinor` and `taxablePayMinor`;
- `exemptions`: the lines, the total and the warnings;
- `withholding`: the monthly exemption, the excess, the slices, the income tax and the national contribution;
- `ssc`: the category, wage, ceiling, contribution wage, rates, employee and employer amounts and surcharge;
- `employeeDeductionsMinor`, `netMinor` and `employerCostMinor`;
- `classified`: the components with their tax and SSC treatment;
- `trace[]`: each step with its rule id, article, English text, Arabic text and amount;
- `warnings[]` (info, review or blocking), `ruleIds[]`, and `explanation.en` / `explanation.ar`.

In Payroll, these become up to three statutory deduction lines:
- `jo-ssc-employee`;
- `jo-income-tax`;
- `jo-national-contribution`, only when it is above zero.

### Warning codes

| Code | Severity | Meaning |
|---|---|---|
| `ssc_category_unverified`, `ssc_grandfathered_ceiling_unverified`, `ssc_ceiling_missing`, `withholding_rule_missing`, `exemption_rule_missing` | blocking | No applicable rule. The employee becomes an exception |
| `dependants_without_certificate`, `non_resident_no_personal_exemption`, `non_resident_dependants_not_eligible`, `tax_treatment_unconfirmed`, `ssc_treatment_unconfirmed`, `component_unclassified`, `end_of_service_manual`, `article_9_cap_applied` | review | The payslip is produced and needs a human check |
| `ssc_wage_derived`, `ssc_ceiling_corroborated` | info | Explains an assumption |

## C. Income tax calculation specification

```
exemptions(year)  = min(personal + dependants×share + additional, 23,000) + 2,000 × certified disabilities
                    (Law Art. 9 and Art. 4; amounts by year from rule JO-IT-010-2019 / JO-IT-010)
annual liability  = progressive(floor_dinar(annual income − exemptions), ANNUAL_BRACKETS)
                  + 1% × max(0, taxable − 200,000)                         (JO-IT-001, JO-NC-001)
```

`progressive` applies each band's rate to its own slice only.

## D. Monthly payroll withholding specification

```
monthly exemption = round_half_up(exemptions(year) ÷ 12)
taxable this month = max(0, floor_dinar(monthly taxable pay − monthly exemption))
income tax         = progressive(taxable this month, MONTHLY_WITHHOLDING_BRACKETS)   (JO-IT-002)
national contrib.  = 1% × max(0, taxable this month − 16,666)                       (JO-NC-002)
```

The rules behind it:
- Monthly taxable pay is the sum of paid components whose tax treatment is `taxable` or `unconfirmed`, minus unpaid leave.
- A component marked `exempt` is left out. `end_of_service` is left out and raises a warning.
- A fully exempt employee (Art. 4 disability) gets a monthly exemption equal to their pay.

## E. Social Security calculation specification

```
scheme     = SSC_SCHEMES in force for profile.ssc.category    (blocking if missing or unverified)
if scheme is outside SSC → 0, 0
if grandfathered 2009 ceiling → blocking (amount unverified)
ceiling    = SSC_CEILINGS in force on the period date         (blocking if missing)
wage       = profile.ssc.reportedContributionWageMinor
             ?? sum(full-month recurring components with SSC treatment included/unconfirmed)
contrib    = min(wage, ceiling)
employee   = round_half_up(contrib × (old age + unemployment employee rates))
employer   = round_half_up(contrib × (old age + injury + maternity + unemployment employer rates + hazardous))
```

Three rules apply on top:
- The **full month** wage is used even for a part month (Law Art. 21(D)).
- The employer amount goes only into the line detail and the employer cost, never into deductions.
- `SSC_HISTORICAL` is never consulted for a current period.

## F. Test suite

**94 tests** in `packages/country-packs/src/jordan/jordan.test.ts` (rules, income tax, exemptions, withholding) and `jordan-payslip.test.ts` (Social Security, components, worked examples, port):

| Group | What it proves |
|---|---|
| Rule register | Every citation is in the source register; ids are unique; no set overlaps in time |
| Progressive income tax | 25,000 → 3,750, not 6,250; zero → zero; exact at every boundary (5,000, 10,000, 15,000, 20,000, 1,000,000); one dinar below and above each boundary; national contribution only above 200,000 |
| Exemptions | A single person gets the personal exemption only; marriage without a certificate gives nothing; one dependants exemption whatever the number of dependants; additional exemptions capped per person and at 3 children, with no double counting; 2019 amounts versus 2020 onwards; a year with no rule blocks; non-resident cases; disability on top of the cap |
| Withholding | The 416 table; nothing below the exemption; monthly national contribution above 16,666; twelve months against the annual liability |
| Social Security | 7.5% / 14.25% applied separately; the employer share never in net pay; the ceiling at 3,732 / 3,733 / 3,734 / 10,000; the 2025 versus 2026 ceiling; a missing year blocks; the public scheme only for the public sector; unverified categories block; the retirement-law category pays 0; the hazardous surcharge on the employer only; the historical 5.5% never used now; half-up rounding |
| Components | Different tax and SSC treatment; unknown codes warned about and taxed; unpaid leave reduces taxable pay |
| Worked examples | All 20, checked against the hand figures and the English and Arabic explanation; annual liability for those with an annual check |
| Port | Other countries and currencies untouched; lines and employer detail; blockers |

Other tests:
- **Payroll module** (`payroll-lifecycle.test.ts`): a blocker becomes an exception and the result is withheld; the statutory detail is passed through to the line.
- **API** (`apps/api/src/payroll/payroll.jordan-pack.spec.ts`):
  - JOD 1,000 → SSC 75, tax 12.500 and net 912.500 through the real `calculateEmployment`;
  - a Saudi entity is untouched;
  - a military profile becomes the exception `jo_ssc_category_unverified`.

The brief's checks map to these tests:

| Brief check | Test |
|---|---|
| No double counting | The additional exemption cap |
| No employer share deducted | "never deducts the employer share" |
| No flat rate | "splits 25,000" |
| No exemption without eligibility | Marriage without a certificate |
| No wrong category | Public scheme only for public; unverified blocks |
| No outdated rate | Historical 5.5% never applied; 2025 versus 2026 ceiling |

## G. Existing implementation compared with the law (brief, phase 15)

| Item | Before PR #68 | After |
|---|---|---|
| Payroll architecture | Generic engine with a `CountryRulePort` seam, wired to `noCountryRules` | Seam kept. Jordan pack wired in the API |
| Salary components | Generic codes with a `payrollTreatmentCode` | Treatment codes `jo.*` classified for tax and SSC. Aliases `ordinary`, `basic` and `taxable` map to basic |
| Statutory deductions | None | SSC employee, income tax, national contribution |
| Income tax / SSC calculation | None | As specified above |
| Hard-coded rates | None | None outside `*-rules.ts` |
| Employee categories / personal facts | None captured | `profileFor` hook; default profile until captured |
| Outdated legislation | n/a | Historical rows kept, never applied |
| Blocking on missing law | n/a | Blockers become exceptions |

## H. Implementation plan (what remains)

| # | Work | Why | Where |
|---|---|---|---|
| 1 | Capture an employee statutory profile (residency, nationality, certificate, support share, documented costs, disabilities, SSC category, January wage) and pass it through `profileFor` | Without it everyone gets the default (personal exemption only) | Work: People or Payroll module, a new table with an audit trail |
| 2 | Add the 2027 ceiling rule before January 2027 payroll | The 2026 rule ends 31/12/2026; 2027 payroll blocks until a rule is added | `ssc-rules.ts` |
| 3 | Set component treatment codes when tenants create components (UI picker over `COMPONENT_CLASSES`) | Unknown codes are warned about and taxed | Compensation UI |
| 4 | Show the bilingual explanation on the payslip view | The data is already on each line | Work web, payslip |
| 5 | Monthly ISTD withholding list and SSC contribution statement exports | Filing obligations | New report |
| 6 | End of service (Art. 4 and the 9% rule) | Currently manual with a warning | Phase 11.2 |
| 7 | Verify and enable the military, small firm and grandfathered ceiling categories | Currently blocked | Professional confirmation, then change the status |
| 8 | **Professional sign-off** on every rule and the ambiguities list (handbook section 25) | Before any real payroll | Owner |
