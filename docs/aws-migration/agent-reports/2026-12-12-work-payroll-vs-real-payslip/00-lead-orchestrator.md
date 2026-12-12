# Munaxa Work payroll vs a real Jordanian payslip (12 Dec 2026)

Analysis only. No code changed. Owner (Tamer) pasted a real payslip calculated by an accountant he
trusts and asked to compare it with how Munaxa Work calculates the same employee. Code read:
munaxa-work `main` at 9c78118 (country pack `packages/country-packs/src/jordan/`, payroll module
`packages/modules/payroll/src/domain/deductions.ts`).

## The payslip (reference)

Basic 1,871.000 + Site allowance 200.000 = gross 2,071.000 JOD. No overtime, other income or absence.
Deductions: Social Security 152.019, Tax 36.267, Provident Fund 37.420, Other deductions 14.813
(total 240.519). Net 1,830.481. The accountant confirmed the employee has the 18,000 family
exemption (9,000 personal + 9,000 dependants).

## Line by line

| Line | Payslip | Munaxa Work (default setup) | Difference | Why |
|---|---|---|---|---|
| Gross | 2,071.000 | 2,071.000 | 0 | Same. |
| Social Security | 152.019 | 155.325 | +3.306 | See 1. Slip = 8.125% of basic. Munaxa = 7.5% of basic + site allowance. |
| Income tax | 36.267 | 36.300 | +0.033 | See 2. Same rules, different rounding of the bands. |
| Provident fund | 37.420 | not supported (manual adjustment 37.420) | 0 if entered by hand | See 3. |
| Other deductions | 14.813 | manual adjustment or configured fixed deduction | 0 if entered | See 4. Unknown what it is. |
| **Net** | **1,830.481** | **1,827.142** | **-3.339** | 3.306 SSC + 0.033 tax. |

Arithmetic checked: 2,071 - 152.019 - 36.267 - 37.420 - 14.813 = 1,830.481 (slip adds up).

### 1. Social Security: 152.019 vs 155.325 [V arithmetic, U reason]

- 152.019 / 1,871 = **8.125%** of basic, exactly (1,871 x 8.125% = 152.01875, rounds to 152.019).
- The legal private-sector employee rate is **7.5%** (6.5% old age/disability/death + 1% unemployment,
  SSC Law Art. 59; pack rule JO-SSC-001). No 2026 rate change was found: the 2026 SSC amendment bill
  is about retirement ages and governance, not rates, and is not in force.
- 7.5% of basic only would be 140.325. 7.5% of the full 2,071 would be 155.325 (what Munaxa does).
- The slip fits exactly **7.5% x (1,871 x 13 / 12) = 7.5% x 2,026.917 = 152.019**. So the most
  likely rule is: SSC wage = basic only (site allowance excluded) **plus one twelfth of a 13th salary**.
  This is a hypothesis; only the accountant can confirm. Other readings (a firm-specific extra
  0.625%) are possible but none matches a known Jordan rule.
- **Site allowance:** the accountant left it out of the SSC wage. Under Coverage Bylaw Art. 10 an
  allowance is in the SSC wage only if it is general, fixed, continuous and earned for the work; a
  site allowance paid only while working on a site can fail "general/continuous". Munaxa has no
  "site allowance" class; a component coded `jo.fixed_allowance` (or an unknown code) is included in
  SSC.
- **How to match in Munaxa today, no code change:** on the employee's payroll profile record the
  wage reported to Social Security for 2026 (`contributionWages`, year 2026). Munaxa then uses that
  figure for the whole year instead of deriving it (Bylaw Art. 14). Recording **2,026.917** gives
  exactly 152.019; recording **1,871.000** gives 140.325. The right figure is the one the company
  actually reported to SSC in January 2026 (it is on the company's SSC statement).

### 2. Income tax: 36.267 vs 36.300 [V]

Both use the 18,000 family exemption, tax the site allowance, and do **not** subtract SSC or the
provident fund from taxable pay.

- Accountant: annual method. (2,071 x 12) - 18,000 = 6,852 taxable a year; 5% x 5,000 + 10% x 1,852
  = 435.200 a year; / 12 = **36.267**.
- Munaxa: ISTD Instructions 2/2019 monthly table, whose bands are whole dinars (0-416 at 5%, 416-832
  at 10%, ...). 2,071 - 1,500 = 571; 5% x 416 + 10% x 155 = **36.300**.
- The 0.033 a month (0.40 a year) comes only from the table using 416 instead of 416.667. The
  employee's annual return settles it. Neither is wrong; Munaxa follows the published monthly table.
  If the owner wants Munaxa to match accountants who work from the annual brackets, the monthly bands
  could use exact twelfths (a small code change, owner decision).
- Munaxa only reaches 36.300 if the profile has the dependants exemption with the family-status
  certificate; with the personal 9,000 alone Munaxa would withhold 135.750.

### 3. Provident fund 37.420 [V]

- 37.420 = exactly **2% of basic**. Not deducted from taxable pay on the slip (tax still fits 18,000).
- Munaxa has **no provident fund feature**. Payroll's configured deductions are per payroll group,
  either a fixed amount or a percentage **of gross** (2% of gross = 41.420, wrong). A percentage of
  basic, and the employer's matching share, are not possible.
- Today: enter 37.420 as a deduction adjustment on each run (manual), or a fixed group deduction if
  everyone in the group pays the same amount.

### 4. Other deductions 14.813 [U]

Not a clean percentage of basic (0.792%) or gross (0.715%). Probably health insurance, a loan, union
fee or similar. Ask the accountant. In Munaxa it would be a loan (if it is a loan), a fixed
deduction, or a run adjustment.

## Verdict

Munaxa's rules are not wrong by Jordan law, but this company applies company-specific rules that
Munaxa can only partly mirror:

1. SSC: matchable today by recording the 2026 SSC wage on the profile (the figure reported to SSC).
   Ask the accountant why 8.125% of basic (13th-salary twelfth?) and whether site allowance is
   excluded for everyone.
2. Tax: 0.033 rounding difference from the official monthly table. Optional change, owner pick.
3. Provident fund: missing feature. Optional new feature, owner pick (owner rule: no new feature
   without his yes).
4. Other deductions: need to know what it is.

## Proposed options (nothing built)

- A. Provident fund as a proper deduction: employee % of basic (or of chosen components), optional
  employer match, shown on the payslip and in the journal, with a setting for whether it reduces
  taxable pay.
- B. "Site allowance" / "allowance excluded from Social Security" component class, so HR can mark an
  allowance taxable but outside SSC without abusing another class.
- C. Monthly tax bands in exact twelfths of the annual brackets (match accountants' annual method).

## Sources

- munaxa-work 9c78118: `packages/country-packs/src/jordan/ssc-rules.ts` (JO-SSC-001 7.5%),
  `ssc-wage.ts` (reported wage per year, Bylaw Art. 14), `components.ts` (classes),
  `income-tax.ts` + `income-tax-rules.ts` (monthly bands 416/832/1,248/1,664),
  `payslip.ts` + `country-rule-port.ts` (taxable pay: only unpaid leave reduces it),
  `packages/modules/payroll/src/domain/deductions.ts` (fixed or % of gross).
- 2026 SSC amendment bill (retirement rules, no rate change found):
  https://www.almamlakatv.com/news/190991 and Al Mamlaka 24 Feb 2026 coverage.
- 2026 SSC ceiling 3,733 (not reached here): https://petra.gov.jo/en/news/ssc-says-jd3733-maximum-wage-for-social-security-deductions
