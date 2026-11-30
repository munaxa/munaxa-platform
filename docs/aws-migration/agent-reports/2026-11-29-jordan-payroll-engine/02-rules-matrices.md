# 02. Rules matrices

Generated from `packages/country-packs/src/jordan/*-rules.ts` at pack version 2026.11.29-1 (munaxa-work PR #68). Money values are in fils (1 JOD = 1,000 fils) and rates in basis points (100 = 1%). Only `verified` and `corroborated` rules are applied by the engine; `unverified` and `historical` rules never produce a figure.

## Income tax rules matrix

### `ANNUAL_BRACKETS`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-IT-001 | Progressive income tax rates for natural persons (annual) | All natural persons (resident and non-resident) on Jordan-source taxable income | `[{"upToMinor":"5000000","basisPoints":"500"},{"upToMinor":"10000000","basisPoints":"1000"},{"upToMinor":"15000000","basisPoints":"1500"},{"upToMinor":"20000000","basisPoints":"2000"},{"upToMinor":"1000000000","basisPoints":"2500"},{"basisPoints":"3000"}]` | Σ over bands of (min(taxable, band top) − band bottom) × band rate, taxable floored to whole JOD | 2019-01-01 | in force | JO-ITL Article 11(أ) as amended by Law No. 38 of 2018; PWC-2026 Personal income tax rates; DELOITTE-2026 Rates, individuals | **corroborated** | high | no | Law text read in a consolidated copy; the official PDF could not be fetched. The 30% band and the dinar rounding are in the copy; a specialist should confirm the rounding wording against the Gazette. |

### `EXEMPTIONS`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-IT-010-2019 | Exemptions for resident natural persons, tax year 2019 | Resident natural persons | `{"personalMinor":"10000000","dependantsMinor":"10000000","additionalTaxpayerMinor":"0","additionalSpouseMinor":"0","additionalPerChildMinor":"1000000","additionalMaxChildren":3,"disabilityPerPersonMinor":"2000000","article9CapMinor":"23000000"}` | see exemption calculation | 2019-01-01 | 2019-12-31 | JO-ITL Article 9 (as amended by Law No. 38 of 2018); Article 4 (disability); JO-ISTD-WHT Articles 5, 7(ض) and 9; DELOITTE-2026 Deductions and allowances | **corroborated** | medium | yes | Historical tax year; kept so 2019 payrolls can be recomputed. |
| JO-IT-010 | Exemptions for resident natural persons, tax year 2020 onward | Resident natural persons | `{"personalMinor":"9000000","dependantsMinor":"9000000","additionalTaxpayerMinor":"1000000","additionalSpouseMinor":"1000000","additionalPerChildMinor":"1000000","additionalMaxChildren":3,"disabilityPerPersonMinor":"2000000","article9CapMinor":"23000000"}` | see exemption calculation | 2020-01-01 | in force | JO-ITL Article 9 (as amended by Law No. 38 of 2018); Article 4 (disability); JO-ISTD-WHT Articles 5, 7(ض) and 9; DELOITTE-2026 Deductions and allowances | **corroborated** | high | yes | Amounts agree across the law copy, the official instructions, Deloitte 2026 and the 2019 press reports. Deloitte describes "family exemptions" as JOD 18,000, which is personal plus dependants, not an extra 18,000. |

### `MONTHLY_WITHHOLDING_BRACKETS`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-IT-002 | Monthly salary withholding table (Instructions No. 2 of 2019, Article 3) | Employees paid by an employer in Jordan | `[{"upToMinor":"416000","basisPoints":"500"},{"upToMinor":"832000","basisPoints":"1000"},{"upToMinor":"1248000","basisPoints":"1500"},{"upToMinor":"1664000","basisPoints":"2000"},{"upToMinor":"83333000","basisPoints":"2500"},{"basisPoints":"3000"}]` | excess = monthly taxable pay − (annual exemptions ÷ 12); withholding = Σ bands over floor(excess to JOD) | 2019-01-01 | in force | JO-ISTD-WHT Article 3(أ); EY-2019-WHT Monthly thresholds | **verified** | high | no | The instruction uses JOD 416 steps (416 × 12 = 4,992, not 5,000), so twelve months of withholding can differ slightly from the annual liability under Article 11. The difference is settled on the annual return, not by the employer. |

### `NATIONAL_CONTRIBUTION_ANNUAL`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-NC-001 | National contribution for natural persons (annual) | Natural persons with taxable income above JOD 200,000 | `{"aboveMinor":"200000000","basisPoints":"100"}` | max(0, taxable − 200,000) × 1% | 2019-01-01 | in force | JO-ITL Article 11 (national contribution paragraph); PWC-2026 National contribution tax; DELOITTE-2026 National contribution tax | **corroborated** | high | no | Collection is suspended by law if public debt reaches its legal limit; no such suspension was found in force. |

### `NATIONAL_CONTRIBUTION_MONTHLY`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-NC-002 | National contribution withheld from salary (monthly) | Employees whose monthly taxable pay exceeds JOD 16,666 | `{"aboveMinor":"16666000","basisPoints":"100"}` | max(0, monthly excess − 16,666) × 1% | 2019-01-01 | in force | JO-ISTD-WHT Article 3(أ); EY-2019-WHT National contribution monthly threshold | **verified** | medium | no | The instruction states the JOD 16,666 monthly threshold. Applied here to the same base as the income tax (pay above the monthly exemptions), matching Article 11 which levies it on taxable income; confirm the base. |

## Social Security rules matrix

### `SSC_CEILINGS`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-SSC-020-2025 | Maximum monthly wage subject to contributions, 2025 | Insured persons under the general ceiling | `"3668000"` | contribution wage = min(wage, 3,668) | 2025-01-01 | 2025-12-31 | JO-SSL Article 20(A)-(B) (JOD 3,000 base, adjusted for inflation each January); JO-SSC-CEILING-2026 Previous year figure; DELOITTE-2026 Social security maximum | **corroborated** | high | no | Article 20(B) sets the adjustment in January, so the annual figure applies from 1 January. |
| JO-SSC-020 | Maximum monthly wage subject to contributions, 2026 | Insured persons under the general ceiling | `"3733000"` | contribution wage = min(wage, 3,733) | 2026-01-01 | 2026-12-31 | JO-SSL Article 20(A)-(B); JO-SSC-CEILING-2026 SSC statement of 14 May 2026 | **corroborated** | medium | no | Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning. |

### `SSC_HAZARDOUS_SURCHARGE`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-SSC-010 | Employer surcharge for hazardous occupations | Insured workers in occupations classified hazardous | `"100"` | employer extra = contribution wage × 1% | 2018-01-01 | in force | JO-SSL Article 64 (early retirement, hazardous professions) | **verified** | medium | yes | Employer cost only; never deducted from the employee. |

### `SSC_HISTORICAL`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-SSC-H01 | Old-age step-up schedule 2014 to 2017 (private sector) | Private-sector insured workers, 2014 to 2017 | `{"employeeOldAgeDisabilityDeath":"550","employeeUnemployment":"100","employerOldAgeDisabilityDeath":"900","employerWorkInjury":"200","employerMaternity":"75","employerUnemployment":"50"}` | historical only | 2014-01-01 | 2017-12-31 | JO-SSL Article 59(A)(1)-(2) | **historical** | medium | no | Whether 2014 is the base year or the first increase is not stated, so per-year figures are not given. |

### `SSC_LEGACY_CEILING`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-SSC-021 | Grandfathered ceiling for persons insured before 15 October 2009 above JOD 5,000 | Insured before Law No. 26 of 2009 with a wage above JOD 5,000 | `"5000000"` | not applied | 2014-03-01 | in force | JO-SSL Article 20(C) | **unverified** | low | yes | The current indexed amount is not published in any source read; payroll for such a person is refused. |

### `SSC_SCHEMES`

| Rule id | Name | Applies to | Value | Formula | From | To | Source (article) | Status | Confidence | Docs needed | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| JO-SSC-001 | Ordinary contributions, private sector | Insured workers of private-sector firms (any nationality, age 16+) | `{"category":"private_sector","contributes":true,"ceiling":"general","rates":{"employeeOldAgeDisabilityDeath":"650","employeeUnemployment":"100","employerOldAgeDisabilityDeath":"1100","employerWorkInjury":"200","employerMaternity":"75","employerUnemployment":"50"}}` | employee = contribution wage × 7.5%; employer = contribution wage × 14.25% | 2018-01-01 | in force | JO-SSL Articles 24(A), 42(1), 48(A)-(B), 59(A)(1)-(2); ALWAKEEL-SSC-2022 Rates by branch; DELOITTE-2026 Social security contributions | **verified** | high | no | Article 59 stepped the old-age rates up each January "as of 1 January 2014" to 6.5% (employee) and 11% (employer); both are reached by 1 January 2018 on either reading of the start year, so this rule starts then. Article 33 lets the Board raise the work-injury rate to 4% for a firm; that firm-specific rate is not modelled. |
| JO-SSC-002 | Contributions, public sector (civil) insured with SSC | Employees of ministries, government departments and official or public institutions insured with SSC | `{"category":"public_sector_civil","contributes":true,"ceiling":"general","rates":{"employeeOldAgeDisabilityDeath":"650","employeeUnemployment":"0","employerOldAgeDisabilityDeath":"1100","employerWorkInjury":"200","employerMaternity":"0","employerUnemployment":"0"}}` | employee = contribution wage × 6.5%; employer = contribution wage × 13% | 2018-01-01 | in force | JO-SSL Article 71 (public sector rates), Articles 43(B) and 49(B) | **verified** | medium | yes | Matches the 19.5% public-sector total reported by the press. A Council of Ministers resolution extending maternity or unemployment insurance to a public body would change this; none was found. |
| JO-SSC-003 | Contributions, Armed Forces and security services | Insured military service persons | `{"category":"military_security","contributes":true,"ceiling":"military","rates":{"employeeOldAgeDisabilityDeath":"650","employeeUnemployment":"0","employerOldAgeDisabilityDeath":"2050","employerWorkInjury":"200","employerMaternity":"0","employerUnemployment":"0"}}` | not applied | 2018-01-01 | in force | JO-SSL Articles 71 and 72(H)(2) | **unverified** | low | yes | Not applied: the step schedule’s base year, the current indexed ceiling and whether maternity and unemployment exclusions reach military persons could not be confirmed. Munaxa Work does not serve the Armed Forces; payroll for this category is refused with a warning. |
| JO-SSC-004 | Persons paying contributions under the Civil or Military Retirement Laws | Persons subject to the civil or military retirement pension laws | `{"category":"retirement_law_member","contributes":false,"ceiling":"general","rates":{"employeeOldAgeDisabilityDeath":"0","employeeUnemployment":"0","employerOldAgeDisabilityDeath":"0","employerWorkInjury":"0","employerMaternity":"0","employerUnemployment":"0"}}` | employee = 0; employer = 0 | 2018-01-01 | in force | JO-SSL Article 4(A)(2) and 4(B)(1) | **verified** | high | yes | Their pension contributions under the retirement laws are outside this pack. |
| JO-SSC-005 | Old-age exclusion for workers up to 28 in small new firms | Workers aged up to 28 in firms of at most 25 workers registered after the amending law, for up to 5 years | `{"category":"small_new_firm_under_28","contributes":true,"ceiling":"general","rates":{"employeeOldAgeDisabilityDeath":"0","employeeUnemployment":"0","employerOldAgeDisabilityDeath":"0","employerWorkInjury":"0","employerMaternity":"0","employerUnemployment":"0"}}` | not applied | 2018-01-01 | in force | JO-SSL Article 5(D) | **unverified** | low | yes | Not applied: the employee and employer rates under the exclusion, and whether the 2019 (Law No. 24) and 2023 (Law No. 11) amendments changed it, could not be read. A payroll for this category is refused with a warning. |

### Procedure rules (`SSC_PROCEDURE_RULES`)

| Rule id | Rule | Citation | Status | Text |
|---|---|---|---|---|
| JO-SSC-030 | Contribution wage is the January wage for the year | Coverage Bylaw 2015, Article 14(أ)-(ب) | **corroborated** | Contributions for a calendar year are calculated on the wage subject to contributions paid in January; later changes are ignored except changes backdated to January. A person joining after January contributes on the wage of the month of joining, for that whole month. |
| JO-SSC-031 | A fraction of a month is a full month | Social Security Law, Article 21(D) | **verified** | Contributions are paid month by month from the start of employment; a fraction of a month counts as a month. |
| JO-SSC-032 | Payment deadline | Social Security Law, Article 22(A)-(D) | **verified** | Employee and employer contributions are paid in the first 15 days of the following month; 1% default interest per month late; 1% per month fine for missing data; 30% fine for not deducting or not paying on real wages (up to 70% of fines can be waived). |
| JO-IT-040 | Withholding remittance and returns | Income Tax Law Article 12; Instructions No. 2 of 2019 Articles 5, 6 and 15 | **verified** | Withheld tax is remitted within 30 days of paying the salary. Monthly lists of employees, salaries and tax withheld are filed the following month; an annual list within 3 months of year end. The employee files the family-status certificate on hiring and on every change; the employer sends ISTD a copy within 30 days. Not remitting is treated as evasion (Article 66). |
| JO-IT-041 | Annual return deadline | Income Tax Law Articles 13, 17(أ) and 18 | **corroborated** | The tax period is the calendar year; a return and any balance are due by the end of the fourth month after it (30 April). Whether salary-only employees are exempt from filing depends on a regulation not read. |

## Exemption eligibility matrix

| Exemption | Amount 2019 | Amount from 2020 | Who may claim | Evidence | Article |
|---|---|---|---|---|---|
| Personal (resident natural person) | 10,000 | 9,000 | Every resident employee; a non-resident Jordanian too | None | ITL Art. 9(أ)(1) |
| Dependants (spouse/children/parents in the household) | 10,000 | 9,000 | One amount whatever the number of dependants; a working woman who supports the family may claim it; shared support split by ratio, otherwise equally | Family status certificate (Instructions Art. 5) | ITL Art. 9(أ)(2) |
| Additional: medical, education, rent, housing interest, legal and engineering services, for taxpayer | n/a | 1,000 | Taxpayer with invoices | Invoices on the annual return | ITL Art. 9(ب) |
| Additional: same, for spouse | n/a | 1,000 | Taxpayer with invoices | Invoices | ITL Art. 9(ب) |
| Additional: per child (max 3) | 1,000 | 1,000 | Taxpayer with invoices | Invoices | ITL Art. 9(ب) |
| Disability | 2,000 | 2,000 | Per person with a disability (taxpayer or dependant) | Official disability certificate | ITL Art. 4 |
| Cap on Article 9 exemptions | 23,000 | 23,000 | Whole family total | | ITL Art. 9(ج) |

Residency: 183 days in the year in Jordan, or a Jordanian serving the state abroad (ITL Art. 2). The engine applies the additional exemptions in monthly withholding only when the employee has filed the invoices with the employer (Instructions Art. 7(ض)); otherwise they are claimed on the annual return.

## Salary component tax and Social Security matrix

| Treatment code | Component | المكوّن | Income tax | SSC | Tax reference | SSC reference | Conditions |
|---|---|---|---|---|---|---|---|
| `jo.basic` | Basic salary | الراتب الأساسي | taxable | included | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 10 (general, fixed, continuous, earned) | Always both. |
| `jo.fixed_allowance` | Fixed monthly allowance (housing, transport, cost of living, cash food) | علاوة أو بدل شهري ثابت (سكن، مواصلات، غلاء معيشة، بدل طعام نقدي) | taxable | included | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 10 (general, fixed, continuous, earned) | Included for SSC when paid to everyone in the grade, fixed in amount, every month. Food in kind is excluded (use jo.meal_in_kind). |
| `jo.fixed_incentive` | Fixed monthly incentive or bonus | حافز أو مكافأة شهرية ثابتة | taxable | included | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 10 (general, fixed, continuous, earned) | Meets all four Article 10 tests. A discretionary bonus is jo.variable_bonus. |
| `jo.sales_commission` | Sales or collection commission | العمولة التجارية لموظفي المبيعات والتحصيل | taxable | included | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 9 exception | Commission of sales and collection staff is not excluded. |
| `jo.overtime` | Overtime | بدل العمل الإضافي | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 1 | Hours beyond legal working hours. |
| `jo.annual_grant` | Annual grant or occasion bonus (13th/14th salary, Eid bonus) | المنح السنوية | taxable | excluded | Income Tax Law Art. 2 (income from employment); Instructions No. 2/2019 Art. 3 (added to the month paid) | Coverage Bylaw Art. 11(أ) item 2 | Taxed in the month it is paid, together with the salary. |
| `jo.variable_bonus` | Performance bonus or incentive without fixity | المكافآت والحوافز التي لا تحمل صفة الثبات | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 10 | Discretionary or variable in amount. |
| `jo.profit_percentage` | Percentage of revenue or profit | النسب المئوية من الإيرادات أو الأرباح | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 9 | Except sales and collection commission. |
| `jo.representation` | Representation allowance | بدل التمثيل | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 4 |  |
| `jo.hospitality` | Hospitality allowance | بدل الضيافة | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 8 |  |
| `jo.telephone` | Telephone allowance | بدل الهاتف | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 19 |  |
| `jo.clothing_allowance` | Clothing or laundry allowance (cash) | بدل الملابس أو غسلها (نقدي) | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) items 5 and 17 | Uniforms and work equipment provided in kind are tax exempt (Art. 4) and are not pay. |
| `jo.meal_in_kind` | Meals or accommodation provided at the work site | الطعام والسكن المقدم في موقع العمل | exempt | excluded | Income Tax Law Art. 4 | Coverage Bylaw Art. 11(أ) item 6 (food in kind) | In kind at the work site only; a cash food allowance is jo.fixed_allowance. |
| `jo.expatriation` | Expatriation or temporary work-abroad allowance | بدل الغربة والعلاوات المؤقتة خارج المملكة | taxable | excluded | Income Tax Law Art. 2 (income from employment); Art. 4 exempts it only for diplomats and public employees | Coverage Bylaw Art. 11(أ) items 7 and 11 | Private-sector employees: taxable. |
| `jo.education_allowance` | Children’s education allowance | بدل تعليم الأبناء | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 13 |  |
| `jo.travel_ticket` | Travel ticket allowance | بدل تذاكر السفر | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 16 |  |
| `jo.leave_encashment` | Cash in lieu of paid leave | البدل النقدي عن الإجازات مدفوعة الأجر | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) item 12 |  |
| `jo.board_remuneration` | Board or committee remuneration | مكافآت أعضاء مجالس الإدارة واللجان | taxable | excluded | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(أ) items 14, 15 and 18 | A permanent statutory committee of full-time public employees is the exception (Art. 11(د)). |
| `jo.expense_reimbursement` | Reimbursement of business expenses against receipts | رد نفقات العمل مقابل فواتير | unconfirmed | excluded | Not addressed in the articles read | Not remuneration for work (Law Art. 2 "Wage") | Repaying the employer’s own costs is not pay for work. The tax text read does not say so expressly, so it is taxed with a warning until a specialist confirms. A flat allowance is not a reimbursement. |
| `jo.car_use` | Payment for using a car for work | بدل استخدام السيارة لأغراض العمل | taxable | unconfirmed | Income Tax Law Art. 2 (income from employment) | Coverage Bylaw Art. 11(ب) | SSC adds the transport allowance of same-grade peers (or up to 5% of the wage) rather than the payment itself. Included in full with a warning until the peer amount is supplied. |
| `jo.end_of_service` | End-of-service gratuity | مكافأة نهاية الخدمة | end_of_service | excluded | Income Tax Law Art. 4; Instructions No. 2/2019 Art. 4 | Not a monthly wage | Exempt for service to 31/12/2009, 50% exempt for 2010 to 2014, first JOD 15,000 exempt for service from 2015; the rest is withheld at 9% (plus 1% national contribution above JOD 200,000). Not taxed through the monthly table. |

A component whose treatment code the pack does not know is taxed and included in the SSC wage, with a review warning on the payslip.
