# Work payslip check: bonus month (basic 1,000 + bonus 2.5 x salary)

Date: 13 Dec 2026. Asked by Tamer: "employee salary 1000, bonus this month 2.5 x salary, 9000 exemption, deduction 34 JOD; bring his payslip and check everything is 100% correct".

## How it was run

- Code: munaxa-work **main `3394f76`** (includes work#154 yearly-bracket tax and work#158 Add a bonus). Testing in AWS was NOT started (owner rule).
- Engine: Payroll's real `calculateEmployment` with the Jordan pack `jordanCountryRules` (pack 2026.12.12-1), exactly as `apps/api/src/payroll/payroll.accountant-payslip.spec.ts` composes them. Script: [bonus-case.spec.ts.txt](bonus-case.spec.ts.txt).
- Inputs: basic 1,000.000 (`jo.basic`, since Jan 2026); bonus = Add a bonus's own `timesOf(1,000, 2.5)` = 2,500.000 as a one-time item in December 2026; profile = resident Jordanian, personal exemption only (no family certificate) = 9,000; fixed "Other deductions" 34.000; no provident fund; no extra salaries setting; no 2026 SSC wage recorded (so Work uses the month's fixed pay, 1,000).
- The bonus was run both as `jo.variable_bonus` and as `jo.annual_grant` (the two bonus kinds): identical results.
- Payslip rendered with the real `PayslipDocument` component (look B): [payslip-en.png](payslip-en.png), [payslip-ar.png](payslip-ar.png), [payslip-en.pdf](payslip-en.pdf). Engine returned no warnings or exceptions.

## Line by line (JOD, 3 decimals)

| Line | Work | Expected (hand) | How expected is worked out | Match |
|---|---:|---:|---|---|
| Basic salary | 1,000.000 | 1,000.000 | input | yes |
| Bonus | 2,500.000 | 2,500.000 | 2.5 x 1,000 | yes |
| **Total income** | **3,500.000** | **3,500.000** | | yes |
| Social Security (employee) | 75.000 | 75.000 | 7.5% x 1,000. Bonus is outside the SSC wage (Coverage Bylaw 2015 Art. 11(a): annual grants and bonuses without fixity). The SSC wage is also the January wage for the whole year | yes |
| Income tax | 479.167 | 479.167 | (3,500 x 12 - 9,000) = 33,000 taxable for the year; 5% x 5,000 = 250 + 10% x 5,000 = 500 + 15% x 5,000 = 750 + 20% x 5,000 = 1,000 + 25% x 13,000 = 3,250 = 5,750; / 12 = 479.1666 -> 479.167 | yes |
| National contribution | 0.000 | 0.000 | only above 200,000 a year | yes |
| Other deductions | 34.000 | 34.000 | input | yes |
| **Total deductions** | **588.167** | **588.167** | 75 + 479.167 + 34 | yes |
| **Net salary** | **2,911.833** | **2,911.833** | 3,500 - 588.167 | yes |
| Employer SSC (not deducted) | 142.500 | 142.500 | 14.25% x 1,000 | yes |

**Verdict: every line is correct to the fils under the method Work uses, which is the method Tamer's accountant used on his 12 Dec payslips** (slip 3: other income 4,187.349 taxed as "whole month x 12", 981.254, matched). No bug found.

## The one thing for the accountant: how a one-off bonus is taxed

Work treats the bonus month as if that month's pay (3,500) were paid all year, then takes 1/12 of the yearly tax. This follows ISTD Instructions 2/2019 Art. 3 (a bonus is added to the month it is paid; monthly, not cumulative) and matches the accountant. It **over-withholds** in a bonus month; the difference comes back on the employee's annual return.

| Method | Income tax this month | Net this month | Tax withheld over 2026 (11 x 12.500 + bonus month) | Real 2026 liability | Over-withheld |
|---|---:|---:|---:|---:|---:|
| A. Work today = accountant ("month x 12", law brackets / 12) | 479.167 | 2,911.833 | 616.667 | 300.000 | 316.667 |
| A'. ISTD printed monthly table (416 JOD steps) | 479.500 | 2,911.500 | 617.000 | 300.000 | 317.000 |
| B. Spread the bonus over the year (12,000 + 2,500 - 9,000 = 5,500 -> 300/yr; normal month 12.500 + extra 150.000) | 162.500 | 3,228.500 | 300.000 | 300.000 | 0.000 |

Real 2026 liability: 1,000 x 12 + 2,500 = 14,500 - 9,000 = 5,500 taxable -> 5% x 5,000 + 10% x 500 = 300.000 (assumes the same salary all year and no other bonus).

Questions for the accountant:
1. Do you withhold a bonus month as "whole month x 12" (method A, what Work does, 479.167) or spread it (method B, 162.500)? Work matches A today; B would be a new setting and needs Tamer's OK.
2. Is this bonus outside the SSC wage (discretionary, not fixed)? Work says yes (75.000). If it is a fixed, promised incentive it would be `jo.fixed_incentive` instead, but the SSC wage is fixed from January anyway, so December SSC stays 75.000.

## Notes

- Not a payslip issue, only the engine's internal text: the Jordan pack's explanation says "Net salary: JOD 2945.833" because it does not know Payroll's own deductions (the 34.000). The payslip document does not show that text, so the employee never sees it. Info only.
- Rendered without the private brand theme package; the payslip uses fixed colours, so the look is the real one.

Sources for rates: [Deloitte Jordan tax highlights 2026](https://www.deloitte.com/content/dam/assets-shared/docs/services/tax/2026/dttl-tax-jordanhighlights-2026.pdf), [PwC Jordan individual taxes](https://taxsummaries.pwc.com/Jordan/Individual/Taxes-on-personal-income); law references as in the Jordan pack (report 2026-11-29-jordan-payroll-engine).
