# 01. Jordan Payroll Tax and Social Security Legal Handbook

Version 2026.11.29-1 · verified on 29 November 2026 · matches munaxa-work pack `jo` version `2026.11.29-1`

Rule ids in brackets, for example [JO-IT-002], refer to the rules matrix ([02-rules-matrices.md](02-rules-matrices.md)). Source ids, for example JO-ISTD-WHT, refer to the source register ([05-source-register.md](05-source-register.md)). This handbook is written for payroll administrators and engineers. **It is not legal advice.** Section 25 lists the points a Jordanian tax and SSC professional must confirm before real payroll runs.

---

## 1. Executive summary

An employer in Jordan does three statutory things with each monthly salary:

1. **Social Security (الضمان الاجتماعي).** Find the employee's insurance category. Take the contribution wage, which is the wage reported in January, built only from items that are general, fixed, continuous and earned for the work. Cap it at the year's ceiling (JOD 3,733 in 2026). Then apply the employee rate and the employer rate separately.
   - A private-sector employee pays **7.5%**: 6.5% old age, disability and death plus 1% unemployment.
   - The employer pays **14.25%** on top: 11% old age, 2% work injury, 0.75% maternity and 0.5% unemployment.
   - The employer share is a cost and is **never deducted** from the salary.
2. **Income tax withholding (اقتطاع ضريبة الدخل).** ISTD Instructions No. 2 of 2019 set the method. It is **monthly and not cumulative**:
   - Take what is paid this month and subtract one twelfth of the employee's annual exemptions.
   - Round down to the dinar.
   - Apply the instruction's own monthly table: 5%, 10%, 15% and 20% on bands of JOD 416, 25% up to JOD 83,333, then 30%.
   - A bonus is taxed in the month it is paid.
   - Differences against the annual liability (Law Art. 11) are settled on the employee's annual return, not by the employer.
3. **National contribution (المساهمة الوطنية).** 1% of taxable income above JOD 200,000 a year, or JOD 16,666 a month in withholding. It applies to employees, but only above that threshold.

**The 5% and 5.5% rates the owner saw.** The private-sector employee rate was **5.5%** for old age, disability and death in 2014. It rose by 0.25 points a year to 6.5% in 2018 (Law Art. 59(A)(2)) [JO-SSC-H01]. A payslip from around 2014 can therefore show 5.5%, or 6.5% if unemployment is included. No **current** statutory category deducts 5%.
- If a current payslip shows 5%, it is one of three things: an employer practice, a deduction on a wage different from the gross, or a category this research could not verify. Military and security services and the small new firm incentive are recorded as `unverified`.
- The engine does not invent a category for it. To explain a specific case, it needs the employee's SSC statement (كشف البيانات التأمينية) and the employer's registration category.

**Married employees.** Being married does not, on its own, give anything. The JOD 9,000 dependants exemption needs dependants the employee supports and a family status certificate filed with the employer. It is one amount however many dependants there are. Two supporters can split it.

## 2. Applicable laws and amendments

| Instrument | Arabic | Status on 29 Nov 2026 | Used for |
|---|---|---|---|
| Income Tax Law No. 34 of 2014 | قانون ضريبة الدخل رقم 34 لسنة 2014 | In force as amended | Definitions, exemptions, rates |
| Law No. 38 of 2018 amending the Income Tax Law | القانون المعدل رقم 38 لسنة 2018 | In force from 1/1/2019 | Current exemptions (9,000 + 9,000 from 2020), additional exemptions, national contribution |
| Executive Instructions No. 2 of 2019 (withholding), amended 16/3/2020 and by Instructions No. 1 of 2021 | تعليمات اقتطاع ضريبة الدخل رقم 2 لسنة 2019 | In force | Monthly withholding method and table, certificates, deadlines |
| Social Security Law No. 1 of 2014 | قانون الضمان الاجتماعي رقم 1 لسنة 2014 | In force as amended | Coverage, rates, ceiling, deadlines, penalties |
| Law No. 7 of 2010 (temporary) and Law No. 26 of 2009 | | Historical. Replaced by Law 1/2014 | The 2009 grandfathered ceiling only (Art. 20(C) of the current law) |
| Bylaw on coverage of insured persons, 2015 | نظام الشمول بتأمينات المؤسسة | In force | Contribution wage items (Arts. 10, 11), January wage (Art. 14) |
| SSC announcement of the 2026 ceiling (14 May 2026) | | In force for 2026 | Ceiling JOD 3,733 |

Later amendments to the Social Security Law (2019 and 2023 laws) were looked for. The rates and ceiling mechanism read in the official consolidated English text match the professional sources for 2026. Amendments that only affect benefits, not contributions, are out of scope.

## 3. Legal source register

See [05-source-register.md](05-source-register.md). Ten documents were read: four official or legal-text sources, one SSC press announcement, one Petra news item, and four professional guides (Deloitte 2026, PwC 2026, EY 2019, Al-Wakeel 2022), used only as corroboration. Two official hosts refused automated reading:
- moin.gov.jo, for the Income Tax Law PDF;
- hcd.gov.jo, for the Arabic Social Security Law.

A faithful copy was used for each, and the rules that cite those copies are marked `corroborated`, not `verified`.

## 4. Income-tax legislation

The articles that matter for payroll:

| Article | Arabic term | English | Payroll impact |
|---|---|---|---|
| Art. 2 | دخل الاستخدام | Employment income covers salaries, wages, allowances, bonuses, commissions and any cash or in-kind benefit | Everything paid is taxable unless Art. 4 exempts it |
| Art. 2 | المقيم | Resident: in Jordan 183 days or more in the tax year, or a Jordanian working for the state abroad | Only residents get Art. 9 exemptions (one exception, section 5) |
| Art. 2 | المعال | Dependant: spouse, children, parents, and relatives to the second degree whom the taxpayer supports | Defines who counts for the dependants exemption |
| Art. 3 | | Income earned in or derived from Jordan is taxable | Covers Jordan-sourced salary of non-residents |
| Art. 4 | الإعفاءات | Exempts specific income, including part of end-of-service pay and the income of blind or totally disabled persons | Full exemption flag; end of service handled manually |
| Art. 9 | الإعفاءات الشخصية | Personal, dependants, additional and cap (section 5) | Monthly exemption = annual ÷ 12 |
| Art. 11 | نسب الضريبة | Progressive rates; national contribution | Annual liability |
| Art. 12 | الاقتطاع | Employer must withhold and remit; withheld tax is credited against the annual liability | Basis of the withholding instructions |
| Art. 13 | الفترة الضريبية | The tax period is the calendar year | Exemptions and liability are per calendar year |
| Art. 14 to 17 | الإقرار | The annual return; an employee with only salary withheld in full may be relieved of filing | Over or under withholding is settled here |

Articles 25 onwards (penalties, objections) were not read and are not used by the engine.

## 5. Exemption rules

The exemptions for a resident natural person (Art. 9, as amended by Law 38/2018) [JO-IT-010-2019, JO-IT-010]:

| Exemption | 2019 | From 2020 | Condition |
|---|---|---|---|
| Personal (الإعفاء الشخصي) | 10,000 | 9,000 | Resident. No proof needed |
| Dependants (إعفاء المعالين) | 10,000 | 9,000 | Supports at least one dependant. **One amount however many dependants.** Withholding needs the family status certificate (شهادة الحالة العائلية), Instructions Art. 5 |
| Additional: taxpayer | n/a | up to 1,000 | Medical, education, rent, housing-loan interest or Murabaha, legal and engineering services, with invoices |
| Additional: spouse | n/a | up to 1,000 | Same, invoices in the spouse's name |
| Additional: each child, up to 3 | 1,000 | 1,000 | Same, per child |
| Disability (الإعاقة) | 2,000 | 2,000 | Per person with a certified permanent disability, Art. 4 |
| **Cap** | 23,000 | 23,000 | Total of Art. 9 exemptions per family |

Rules that commonly go wrong:
- **Shared support.** When two people support the same dependants, for example a working couple, the dependants exemption is split by their support ratio, otherwise equally. A working woman who supports the family may claim it.
- **Non-residents.** A non-resident gets no personal exemption. A non-resident **Jordanian** may still claim the dependants exemption for dependants living in Jordan.
- **Additional exemptions in monthly withholding.** The employer gives these only against invoices filed with it (Instructions Art. 7(ض)). Otherwise the employee claims them on the annual return.
- **Donations.** Deductible on the annual return within the law's limits. They are not part of employer withholding and are not modelled.
- **Other income.** Exemptions are per taxpayer, not per employer. An employee with two employers must claim exemptions through one only. Other income is declared on the annual return.

## 6. Eligibility matrix

| Employee situation | Personal | Dependants | Additional | Legal condition |
|---|---|---|---|---|
| Single, resident, no dependants | 9,000 | 0 | Own invoices, up to 1,000 | Art. 9(أ)(1) |
| Single, supports parents | 9,000 | 9,000 with certificate | Own invoices, up to 1,000 | Parents are dependants (Art. 2). Certificate needed (Instr. Art. 5) |
| Married, spouse has no income | 9,000 | 9,000 with certificate | Taxpayer + spouse, up to 1,000 each | The employee supports the spouse |
| Married, spouse has income | 9,000 | Shared: by ratio, otherwise half each | Each claims their own | The spouse is a supporter, not a dependant |
| Married with children | 9,000 | 9,000 with certificate (one amount) | Plus up to 1,000 per child, max 3 | Number of children does not raise the dependants exemption |
| Married, not the supporter | 9,000 | 0 (the supporting spouse claims it) | Own invoices | Only the supporter claims |
| Dependant with a disability | 9,000 | As above | Plus 2,000 per certified person | Art. 4, certificate needed |
| Non-resident non-Jordanian | 0 | 0 | 0 | Art. 9 is for residents |
| Non-resident Jordanian | 0 | 9,000 if dependants live in Jordan | 0 | Art. 9 |
| Resident non-Jordanian | 9,000 | 9,000 with certificate | Invoices | Nationality does not matter once resident |
| Blind or totally disabled | Income fully exempt | | | Art. 4, proof needed |

All amounts are JOD a year for 2020 onwards, and the total is capped at 23,000.

## 7. Tax brackets

Annual brackets on taxable income (Art. 11, from 1/1/2019) [JO-IT-001]:

| Taxable income (JOD) | Rate |
|---|---|
| 0 to 5,000 | 5% |
| 5,000 to 10,000 | 10% |
| 10,000 to 15,000 | 15% |
| 15,000 to 20,000 | 20% |
| 20,000 to 1,000,000 | 25% |
| Above 1,000,000 | 30% |

**Marginal method.** Each slice is taxed at its own rate. No rate is ever applied to the whole income. For a taxable income of JOD 25,000:

> 5,000 × 5% = 250; 5,000 × 10% = 500; 5,000 × 15% = 750; 5,000 × 20% = 1,000; 5,000 × 25% = 1,250. Total **JOD 3,750**.
> A flat 25% would give 6,250, which is wrong. The test suite checks this case and every bracket boundary, one dinar either side.

## 8. Income-tax calculation methodology

There are four separate calculations:

| Calculation | Who | Method | Engine |
|---|---|---|---|
| Monthly employer withholding | Employer | Instructions Art. 3(أ): monthly pay − exemptions ÷ 12, monthly table | `monthlyWithholding` (what is deducted) |
| Annual final liability | ISTD on the return | Art. 11 on the year's taxable income, rounded down | `annualLiability` (reconciliation only) |
| Employee tax return | Employee | Liability − tax withheld = payable or refund (Art. 12) | Not in the engine |
| Annual projection (estimate) | Optional | Annualise and divide by 12 | **Not used.** It is not the method in the instructions |

Taxable income is rounded down to the whole dinar (Art. 11). Percentages are rounded half up to the fils.

## 9. Social Security legislation

Social Security Law No. 1 of 2014 covers every worker of 16 or older under a contract in Jordan, whatever their nationality (Art. 4(A)). People covered by the Civil or Military Retirement Law are outside it (Art. 4(B)(1)) [JO-SSC-004]. The insurance branches:

| Branch | Arabic | Article | Who pays |
|---|---|---|---|
| Work injury | إصابات العمل | 24(A) | Employer 2% (the Board may raise it to 4%, Art. 33) |
| Maternity | الأمومة | 42 | Employer 0.75% |
| Unemployment | التعطل عن العمل | 48 | Employee 1%, employer 0.5% |
| Old age, disability and death | الشيخوخة والعجز والوفاة | 59 | Employee 6.5%, employer 11% (after the 2014 to 2018 steps) |
| Health insurance | التأمين الصحي | | Not activated. Not applied |

## 10. Contribution rates

| Category | Employee | Employer | Total | Status |
|---|---|---|---|---|
| Private sector (from 1/1/2018) [JO-SSC-001] | 7.5% | 14.25% | 21.75% | verified |
| Public sector, civil, insured with SSC (Art. 71) [JO-SSC-002] | 6.5% | 13% (11% + 2% injury) | 19.5% | corroborated. Maternity and unemployment are excluded (Arts. 43(B), 49(B)) |
| Hazardous occupation surcharge (Art. 64) [JO-SSC-010] | 0 | +1% | | corroborated |
| Military and security services [JO-SSC-003] | 18.5% rising 1 point a year from 2020 to 20.5% (total); split not confirmed | | | **unverified**: blocks |
| Small new firm, young workers (Art. 5(D)) [JO-SSC-005] | Old age contribution partly waived | | | **unverified**: blocks |
| Under the Civil or Military Retirement Law [JO-SSC-004] | 0 | 0 | 0 | verified: outside SSC |

## 11. Social Security contribution wage

Coverage Bylaw Art. 10 sets the test. An item is in the wage when it is **general** (paid to everyone of the grade), **fixed** in amount, **continuous** (every month) and **earned** for the work.

Art. 11(أ) then lists items that are excluded whatever they are called. Examples are overtime, annual grants, representation, clothing, food in kind, expatriation, hospitality, profit shares, bonuses that are not fixed, leave encashment, education allowance, board pay, telephone and travel tickets. Sales commission **stays included**. Renaming an item does not move it (Art. 11(ج)).

The **January wage** applies for the whole calendar year (Art. 14). A person joining later contributes on the wage of the month they join. A fraction of a month counts as a whole month (Law Art. 21(D)), so a mid-month joiner contributes on a full month's wage.

## 12. Contribution wage ceiling

Law Art. 20 set a JOD 3,000 ceiling, adjusted every January by inflation.

| Year | Ceiling | Rule | Status |
|---|---|---|---|
| 2025 | 3,668 | JO-SSC-020-2025 | corroborated |
| 2026 | 3,733 | JO-SSC-020 | corroborated (SSC announcement, 14 May 2026) |
| 2027 | not yet announced | none | no rule, so the engine blocks and does not guess |

Art. 20(C): people insured before 15/10/2009 with a higher wage keep the older ceiling. The current amount of that ceiling is not published in any source read [JO-SSC-021, unverified], so the engine blocks these employees.

## 13. Employee category matrix

| Category | Income tax | SSC scheme | Engine |
|---|---|---|---|
| Private sector, resident | Art. 9 exemptions, monthly table | 7.5% / 14.25% | Applied |
| Private sector, non-resident | No personal exemption | 7.5% / 14.25% (nationality irrelevant) | Applied, with a review warning |
| Public civil servant insured with SSC | Same as above | 6.5% / 13% | Applied |
| Civil or military pensions law | Same | Outside SSC | Applied (0) |
| Military or security services | Same | Unverified | Blocked |
| Small new firm incentive | Same | Unverified | Blocked |
| Grandfathered 2009 ceiling | Same | Ceiling unverified | Blocked |
| Hazardous occupation | Same | +1% employer | Applied |

## 14. Special and historical rates

| Period | Employee old age | Employer old age | Employee total (private) | Source |
|---|---|---|---|---|
| 2014 | 5.5% | 9% | 6.5% (+1% unemployment) | Art. 59 steps [JO-SSC-H01] |
| 2015 | 5.75% | 9.5% | 6.75% | " |
| 2016 | 6.0% | 10% | 7.0% | " |
| 2017 | 6.25% | 10.5% | 7.25% | " |
| From 2018 | 6.5% | 11% | 7.5% | Art. 59(A) [JO-SSC-001] |

Historical rules are kept so an old payslip can be explained, but the engine never applies them to a current period. A **5%** employee rate appears in no category read. An employer applying 5% is either following its own practice, applying the rate to a different wage, or relying on a category the law gives that could not be verified. Section 25 says what to collect to resolve it.

## 15. Salary component classification

See the full matrix in [02-rules-matrices.md](02-rules-matrices.md#salary-component-tax-and-social-security-matrix). In short:

- **Taxed and in the SSC wage:** basic salary, fixed allowances (housing, transport, cost of living, cash food), a fixed monthly incentive and sales or collection commission.
- **Taxed but not in the SSC wage** (Art. 11(أ)): overtime, annual grants and occasion bonuses, performance bonuses without fixity, profit percentages, representation, hospitality, telephone, cash clothing allowance, expatriation, education allowance, travel tickets, leave encashment and board pay.
- **Neither:** meals or accommodation provided at the work site.
- **Reimbursement of business expenses against receipts:** outside the SSC wage. For tax it is marked `unconfirmed`. A genuine reimbursement repays what the employee spent for the employer and is not a benefit. A flat "allowance" paid without receipts is income and should use a taxable code.
- **Payment for using a car for work:** taxed. Its SSC treatment is `unconfirmed`, so it is included with a review warning.
- **End of service:** a separate regime (Art. 4, then 9% after the exemption by service). The engine raises `end_of_service_manual` and does not calculate it.
- **Shift and on-call pay, medical cover and holiday pay:** no separate class. Use `jo.fixed_allowance` when the item is fixed and paid every month, otherwise `jo.variable_bonus`. Holiday pay is ordinary salary. Employer group medical cover is not classified and needs confirmation (section 25).
- **Any other code:** taxed and included in the SSC wage, with a `component_unclassified` warning.

## 16. Monthly withholding methodology

Instructions No. 2 of 2019, Art. 3(أ) [JO-IT-002, JO-NC-002]:

1. **Monthly taxable pay** = everything paid this month that is taxable, minus deductions for unpaid leave.
2. **Monthly exemption** = the employee's annual exemptions for the year ÷ 12.
3. **Taxable this month** = (1) − (2), rounded down to the dinar, and not below zero.
4. **Tax** = the monthly table: 5% on the first 416, 10% on the next 416, 15% on the next 416, 20% on the next 416, 25% up to 83,333 and 30% above.
5. **National contribution** = 1% of (3) above 16,666.

Situations the method handles:

| Situation | How the method handles it |
|---|---|
| Salary change | The new pay is used from the month it is paid. There is no recalculation of earlier months |
| Bonus or variable pay | Added to the month it is paid |
| Joining mid-year | The full monthly exemption still applies to each month paid. Any over-withholding is refunded on the annual return |
| Leaving mid-year | Same as joining |
| Family status changes | The new exemption applies from the month the employer receives the new certificate |
| Previous employer's withholding | Not carried over. Settled on the annual return |

This method was checked against the four year-end figures in the worked examples. The monthly table gives slightly different totals from Art. 11 because 416 × 12 is 4,992, not 5,000. This is intended by the instructions and is reconciled on the return.

## 17. National contribution

Law Art. 11, added by Law 38/2018:
- **Who:** individuals, including employees.
- **Rate:** 1% of taxable income above JOD 200,000 a year [JO-NC-001].
- **Withholding:** 1% of the monthly taxable amount above JOD 16,666 (Instructions Art. 3(أ)) [JO-NC-002].
- It is separate from income tax and is shown on its own payslip line (`jo-national-contribution`).
- Below the threshold the engine produces **no line at all**, not a zero line.

## 18. Employee scenarios

The twenty scenarios the brief asked for are worked in [03-worked-examples.md](03-worked-examples.md), with the hand calculation beside the engine's trace.

## 19. Employer obligations

- **Income tax (Law Art. 12, Instructions):**
  - withhold each month;
  - remit within 30 days of withholding;
  - file the monthly withholding list in the following month and the annual list within 3 months of the year end;
  - keep each employee's family status certificate and invoices;
  - give each employee a certificate of tax withheld.
- **Social Security (Law Arts. 20 to 22):**
  - register every worker;
  - report the January wage;
  - deduct the employee share and pay it with the employer share in the first 15 days of the next month.

## 20. Tax reporting

ISTD receives the monthly and annual withholding lists through its e-services. The engine produces the figures and their trace. It does not file. Producing the lists in ISTD's format is a follow-up (section 27).

## 21. Social Security reporting

SSC receives the monthly contribution statement, along with joiners, leavers and wage changes, through its e-services. As with tax, filing is a follow-up.

## 22. Deadlines

| Obligation | Deadline | Late consequence | Source |
|---|---|---|---|
| Remit income tax withheld | 30 days from withholding | Law penalties (Art. 25 onwards, not read) | Instructions |
| Monthly withholding list | Following month | | Instructions |
| Annual withholding list | 3 months after year end | | Instructions |
| SSC contributions | First 15 days of the next month | 1% interest a month; 30% fine for not paying on the real wage | Law Art. 22 [JO-SSC-032] |

## 23. Payroll examples

See [03-worked-examples.md](03-worked-examples.md). Three headline figures for March 2026, single resident private-sector employee:

| Monthly salary | SSC employee | Income tax | Net | Employer SSC |
|---|---|---|---|---|
| JOD 1,000 | 75.000 | 12.500 | 912.500 | 142.500 |
| JOD 1,500 | 112.500 | 54.200 | 1,333.300 | 213.750 |
| JOD 5,000 | 279.975 (capped at 3,733) | 854.500 | 3,865.525 | 531.953 |

## 24. Frequently asked questions

- **Why is my tax different from a colleague's on the same salary?** Most likely because of a different exemption: a filed family status certificate, invoices, a disability certificate, or residency. Each payslip shows its monthly exemption and the article for it.
- **Why is my Social Security on less than my salary?** Because only the fixed items are in the contribution wage, it is capped at JOD 3,733, and it is the January wage.
- **Is the employer's 14.25% taken from my pay?** No. It is shown on the payslip as the employer's cost and is not deducted.
- **Why did my tax jump in the bonus month?** The bonus is added to that month's pay under the instructions. The annual return settles any excess.
- **I am married. Why don't I get the family exemption?** It needs dependants you support and a filed family status certificate. Marriage alone does not give it.

## 25. Legal ambiguities

These need confirmation from a Jordanian tax and SSC professional, ISTD or SSC before production:

1. **2026 ceiling timing.** The 2026 ceiling (3,733) was announced on 14 May 2026. Were January to April contributions above 3,668 due retroactively?
2. **Grandfathered ceiling amount.** The current amount of the Art. 20(C) grandfathered ceiling.
3. **Military and security services.** The rates and their employee and employer split.
4. **Small new firm incentive.** The current conditions and rates of the Art. 5(D) incentive.
5. **Public-sector rates.** The public-sector (Art. 71) rates for 2026. These are corroborated only.
6. **The withholding table.** That the monthly table of Instructions No. 2 of 2019, as amended in 2021, is still the table in force. The official PDF's text layer was unreadable, so the wording was read in a copy.
7. **Unconfirmed components.** The tax treatment of expense reimbursements, the SSC treatment of car-use payments, and the treatment of employer group medical cover.
8. **Residency.** The treatment of an employee who becomes resident part way through the year.
9. **End of service.** The tax on end-of-service pay.
10. **The 5% rate.** The reason for any current 5% deduction. Collect the employee's SSC statement and the employer's SSC registration category.

## 26. Risk areas

- **Under-paying SSC.** Paying SSC on less than the real wage costs a 30% fine. Unknown components are therefore treated as included, with a warning.
- **Granting the dependants exemption without a certificate.** The engine does not grant it, and warns instead.
- **A missing ceiling for a new year.** The engine blocks until the year's rule is added. The 2026 rule ends on 31/12/2026, so a **2027 rule must be added before January 2027 payroll**.
- **Exemptions claimed twice.** An employee with two employers could claim through both. The engine cannot see other employers, so the employer must ask.

## 27. Implementation rules

1. Every figure is a rule in `packages/country-packs/src/jordan/*-rules.ts`, with dates, article, source and status. No other file holds a Jordanian rate.
2. Only `verified` and `corroborated` rules are applied. An `unverified` rule produces a **blocking** warning, the employee becomes a payroll exception, and the run cannot be finalized.
3. A law change is a **new rule row** with a new `effectiveFrom`. Old rows are never edited, so past payslips stay reproducible.
4. Money is integer fils and rates are basis points. There is no floating point.
5. Every line carries the pack version, the rule ids, and an English and Arabic explanation.
6. The employer share is recorded in the line detail and never deducted.

## 28. Legal references and links

See [05-source-register.md](05-source-register.md) for every URL. The main official ones:
- ISTD withholding instructions: istd.gov.jo, executive instructions page.
- SSC Law, official English PDF: ssc.gov.jo.
- Income Tax Law: the moin.gov.jo consolidated PDF, which could not be fetched; a copy was read instead.

## 29. Version history

| Version | Date | Change |
|---|---|---|
| 2026.11.29-1 | 29 Nov 2026 | First version: income tax withholding, national contribution, Social Security (private, public civil, retirement-law), 2025 and 2026 ceilings |

## 30. Date of verification

All sources were read on **29 November 2026**. The ISTD executive instructions page showed a last update of 29/11/2026. Rules must be checked again:
- before January 2027 payroll, for the new ceiling;
- whenever ISTD or SSC publish a change.
