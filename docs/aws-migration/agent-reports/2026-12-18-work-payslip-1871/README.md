# Work payslip for basic 1,871 + allowance 200 (18 Dec 2026)

Owner asked to see a payslip for an employee with basic salary 1,871 JOD, allowance 200 JOD,
another deduction of 14.813 and provident fund 37.420.

Run locally only (Testing stays off). Work main `4d450f8`, Payroll's real calculation with the
Jordan pack (same set-up as `apps/api/src/payroll/payroll.accountant-payslip.spec.ts`, period
December 2026), drawn with the real admin `PayslipDocument` (look B). Employee name, department
and code on the picture are made up.

| Line | JOD |
| --- | ---: |
| Basic salary | 1,871.000 |
| Site allowance (taxed, outside social security) | 200.000 |
| **Total income** | **2,071.000** |
| Social security 7.5% of 2,026.917 (basic x 13/12) | -152.019 |
| Income tax (yearly brackets / 12, family exemption 18,000) | -36.267 |
| Provident fund 2% of basic | -37.420 |
| Other deductions | -14.813 |
| **Total deductions** | **-240.519** |
| **Net salary** | **1,830.481** |

Same net as the accountant's real slip of 12 Dec, to the fils. The calculation spec passes on main.

Settings this needs in Work: allowance class "Site allowance", provident fund employee 2% on basic,
"Extra salaries a year" = 1 (or the 2026 SSC wage on the profile), family exemption on the payroll
profile, and a fixed "Other deductions" of 14.813.

Pictures: `payslip-en.png`, `payslip-ar.png`. No code changed, nothing deployed.

## If the company pays only 12 salaries a year (owner question)

"Extra salaries a year" = 0, so social security is 7.5% of basic 1,871 = **140.325** (allowance still
outside). Income tax (36.267), provident fund (37.420) and other deductions (14.813) do not change.
Total deductions 228.825, **net 1,842.175** (11.694 more each month). Pictures:
`payslip-12-salaries-en.png`, `payslip-12-salaries-ar.png`.

## With a bonus of 4,187.249 and other deductions 1.000 (owner question)

Bonus as `jo.variable_bonus` (taxed, outside social security), 13th-salary setting kept.

| Line | JOD |
| --- | ---: |
| Basic + site allowance + bonus | 6,258.249 |
| Social security (unchanged) | -152.019 |
| Income tax (month x 12, yearly brackets / 12) | -981.229 |
| Provident fund | -37.420 |
| Other deductions | -1.000 |
| **Net salary** | **5,086.581** |

The accountant's third slip (12 Dec) had 4,187.349 and net 5,086.656; Work gives that exactly for .349.
Pictures: `payslip-bonus-en.png`, `payslip-bonus-ar.png`.
