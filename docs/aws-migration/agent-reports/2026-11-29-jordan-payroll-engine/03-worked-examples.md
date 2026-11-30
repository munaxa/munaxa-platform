# 03. Worked examples

Twenty examples. The expected figures were computed by hand from the rules and are asserted by the test suite (`jordan-payslip.test.ts`); the trace below each one is the engine's own output, generated from the pack, so the hand arithmetic and the code are checked against each other. Period: March 2026, private-sector employer, default profile unless stated. Amounts in JOD.

## 1. Single employee, JOD 500 a month

**Assumptions:** Resident, no certificate, private sector.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 37.500 | 37.500 |
| SSC employer (not deducted) | 71.250 | 71.250 |
| Monthly exemption | 750.000 | 750.000 |
| Income tax withheld | 0.000 | 0.000 |
| Net pay | 462.500 | 462.500 |
| Employer cost | 571.250 | 571.250 |

**Trace**

- Taxable pay this month = JOD 500.000 = JOD 500.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 500.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 500.000 = JOD 37.500 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 500.000 = JOD 71.250, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 500.000 − 750.000, rounded down = JOD 0.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**Annual check:** income JOD 6000.000, Article 11 liability by hand JOD 0.000. 6,000 is below the 9,000 personal exemption.

**English:** Pay is below one twelfth of the personal exemption (750), so no income tax. Social Security 7.5% is deducted; the employer pays 14.25% on top.

**العربية:** الراتب أقل من جزء من اثني عشر من الإعفاء الشخصي (750)، فلا ضريبة دخل. يُقتطع 7.5% للضمان، ويدفع صاحب العمل 14.25% إضافية.

## 2. Single employee, JOD 750 a month

**Assumptions:** Resident, no certificate.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 56.250 | 56.250 |
| SSC employer (not deducted) | 106.875 | 106.875 |
| Income tax withheld | 0.000 | 0.000 |
| Net pay | 693.750 | 693.750 |

**Trace**

- Taxable pay this month = JOD 750.000 = JOD 750.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 750.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 750.000 = JOD 56.250 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 750.000 = JOD 106.875, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 750.000 − 750.000, rounded down = JOD 0.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**Annual check:** income JOD 9000.000, Article 11 liability by hand JOD 0.000. Exactly the personal exemption.

**English:** Pay equals the monthly exemption exactly: taxable income is zero.

**العربية:** الراتب يساوي الإعفاء الشهري تماماً: الدخل الخاضع صفر.

## 3. Single employee, JOD 1,000 a month

**Assumptions:** Resident, no certificate.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 75.000 | 75.000 |
| SSC employer (not deducted) | 142.500 | 142.500 |
| Income tax withheld | 12.500 | 12.500 |
| Net pay | 912.500 | 912.500 |

**Trace**

- Taxable pay this month = JOD 1000.000 = JOD 1000.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1000.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1000.000 = JOD 75.000 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1000.000 = JOD 142.500, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1000.000 − 750.000, rounded down = JOD 250.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 250.000 − 0.000) = JOD 12.500 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**Annual check:** income JOD 12000.000, Article 11 liability by hand JOD 150.000. 3,000 × 5% = 150 = 12 × 12.500.

**English:** 250 above the monthly exemption, all in the 5% band: 12.500 a month.

**العربية:** 250 ديناراً فوق الإعفاء الشهري، كلها في شريحة 5%: 12.500 دينار شهرياً.

## 4. Single employee, JOD 1,500 a month

**Assumptions:** Resident, no certificate.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 112.500 | 112.500 |
| SSC employer (not deducted) | 213.750 | 213.750 |
| Income tax withheld | 54.200 | 54.200 |
| Net pay | 1333.300 | 1333.300 |

**Trace**

- Taxable pay this month = JOD 1500.000 = JOD 1500.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1500.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1500.000 = JOD 112.500 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1500.000 = JOD 213.750, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1500.000 − 750.000, rounded down = JOD 750.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 750.000 − 416.000) = JOD 33.400 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**Annual check:** income JOD 18000.000, Article 11 liability by hand JOD 650.000. 5,000 × 5% + 4,000 × 10% = 650; twelve months withhold 650.400 because the monthly bands are 416, not 416.667.

**English:** Taxable 750: 416 at 5% (20.800) + 334 at 10% (33.400) = 54.200.

**العربية:** الخاضع 750: 416 بنسبة 5% (20.800) + 334 بنسبة 10% (33.400) = 54.200.

## 5. Single employee, JOD 2,000 a month

**Assumptions:** Resident, no certificate.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 150.000 | 150.000 |
| SSC employer (not deducted) | 285.000 | 285.000 |
| Income tax withheld | 125.200 | 125.200 |
| Net pay | 1724.800 | 1724.800 |

**Trace**

- Taxable pay this month = JOD 2000.000 = JOD 2000.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 2000.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 2000.000 = JOD 150.000 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 2000.000 = JOD 285.000, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 2000.000 − 750.000, rounded down = JOD 1250.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 832.000 − 416.000) = JOD 41.600 _(JO-IT-002, Instructions Art. 3(أ))_
- 15% × (JOD 1248.000 − 832.000) = JOD 62.400 _(JO-IT-002, Instructions Art. 3(أ))_
- 20% × (JOD 1250.000 − 1248.000) = JOD 0.400 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**Annual check:** income JOD 24000.000, Article 11 liability by hand JOD 1500.000. 250 + 500 + 750 = 1,500 vs 1,502.400 withheld.

**English:** Taxable 1,250: 20.800 + 41.600 + 62.400 + 2 × 20% (0.400) = 125.200.

**العربية:** الخاضع 1,250: 20.800 + 41.600 + 62.400 + 2 × 20% (0.400) = 125.200.

## 6. Married, no children, certificate filed

**Assumptions:** JOD 2,000 a month; supports the spouse; dependants exemption claimed with certificate.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 150.000 | 150.000 |
| Monthly exemption | 1500.000 | 1500.000 |
| Income tax withheld | 29.200 | 29.200 |

**Trace**

- Taxable pay this month = JOD 2000.000 = JOD 2000.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 2000.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 2000.000 = JOD 150.000 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 2000.000 = JOD 285.000, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 18000.000 ÷ 12 = JOD 1500.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 2000.000 − 1500.000, rounded down = JOD 500.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 500.000 − 416.000) = JOD 8.400 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**Annual check:** income JOD 24000.000, Article 11 liability by hand JOD 350.000. 24,000 − 18,000 = 6,000: 250 + 100.

**English:** Personal 9,000 + dependants 9,000 = 18,000 a year (1,500 a month). Taxable 500: 20.800 + 8.400.

**العربية:** إعفاء شخصي 9,000 + معالين 9,000 = 18,000 سنوياً (1,500 شهرياً). الخاضع 500: 20.800 + 8.400.

## 7. Married with one child, documented costs

**Assumptions:** JOD 2,000; certificate; documented costs of JOD 1,000 each for taxpayer, spouse and the child.

| | Expected (hand) | Engine |
|---|---|---|
| Monthly exemption | 1750.000 | 1750.000 |
| Income tax withheld | 12.500 | 12.500 |

**Trace**

- Taxable pay this month = JOD 2000.000 = JOD 2000.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 2000.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 2000.000 = JOD 150.000 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 2000.000 = JOD 285.000, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 21000.000 ÷ 12 = JOD 1750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 2000.000 − 1750.000, rounded down = JOD 250.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 250.000 − 0.000) = JOD 12.500 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** 9,000 + 9,000 + 1,000 + 1,000 + 1,000 = 21,000 (1,750 a month). Taxable 250 at 5%.

**العربية:** 9,000 + 9,000 + 1,000 + 1,000 + 1,000 = 21,000 (1,750 شهرياً). الخاضع 250 بنسبة 5%.

## 8. Married with three children, all exemptions documented

**Assumptions:** JOD 2,500; certificate; JOD 1,000 documented for taxpayer, spouse and each of three children.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 187.500 | 187.500 |
| Monthly exemption | 1916.667 | 1916.667 |
| Income tax withheld | 37.500 | 37.500 |

**Trace**

- Taxable pay this month = JOD 2500.000 = JOD 2500.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 2500.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 2500.000 = JOD 187.500 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 2500.000 = JOD 356.250, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 23000.000 ÷ 12 = JOD 1916.667 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 2500.000 − 1916.667, rounded down = JOD 583.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 583.000 − 416.000) = JOD 16.700 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**Annual check:** income JOD 30000.000, Article 11 liability by hand JOD 450.000. 30,000 − 23,000 = 7,000: 250 + 200.

**English:** Total 23,000, the Article 9 maximum. Taxable 583.333, rounded down to 583: 20.800 + 16.700.

**العربية:** المجموع 23,000 وهو الحد الأعلى للمادة 9. الخاضع 583.333 مقرباً إلى 583: 20.800 + 16.700.

## 9. Single employee with documented medical costs

**Assumptions:** JOD 1,200; JOD 1,400 of documented medical invoices (capped at 1,000).

| | Expected (hand) | Engine |
|---|---|---|
| Monthly exemption | 833.333 | 833.333 |
| Income tax withheld | 18.300 | 18.300 |

**Trace**

- Taxable pay this month = JOD 1200.000 = JOD 1200.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1200.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1200.000 = JOD 90.000 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1200.000 = JOD 171.000, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 10000.000 ÷ 12 = JOD 833.333 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1200.000 − 833.333, rounded down = JOD 366.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 366.000 − 0.000) = JOD 18.300 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** 9,000 + 1,000 (cap) = 10,000; taxable 366.667 rounded down to 366 at 5%.

**العربية:** 9,000 + 1,000 (السقف) = 10,000؛ الخاضع 366.667 مقرباً إلى 366 بنسبة 5%.

## 10. Employee with a dependant with a disability

**Assumptions:** JOD 2,000; certificate; one child with a Higher Council disability certificate.

| | Expected (hand) | Engine |
|---|---|---|
| Monthly exemption | 1666.667 | 1666.667 |
| Income tax withheld | 16.650 | 16.650 |

**Trace**

- Taxable pay this month = JOD 2000.000 = JOD 2000.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 2000.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 2000.000 = JOD 150.000 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 2000.000 = JOD 285.000, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 20000.000 ÷ 12 = JOD 1666.667 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 2000.000 − 1666.667, rounded down = JOD 333.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 333.000 − 0.000) = JOD 16.650 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** 18,000 + 2,000 disability = 20,000; taxable 333 at 5%.

**العربية:** 18,000 + 2,000 إعاقة = 20,000؛ الخاضع 333 بنسبة 5%.

## 11. Spouse also works and they share the dependants exemption equally

**Assumptions:** JOD 1,500; certificate; dependants exemption split 50/50 with the working spouse.

| | Expected (hand) | Engine |
|---|---|---|
| Monthly exemption | 1125.000 | 1125.000 |
| Income tax withheld | 18.750 | 18.750 |

**Trace**

- Taxable pay this month = JOD 1500.000 = JOD 1500.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1500.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1500.000 = JOD 112.500 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1500.000 = JOD 213.750, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 13500.000 ÷ 12 = JOD 1125.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1500.000 − 1125.000, rounded down = JOD 375.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 375.000 − 0.000) = JOD 18.750 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** 9,000 + 4,500 (half) = 13,500; taxable 375 at 5%. Each spouse keeps their own personal exemption.

**العربية:** 9,000 + 4,500 (النصف) = 13,500؛ الخاضع 375 بنسبة 5%. لكل من الزوجين إعفاؤه الشخصي.

## 12. Married employee who is not the supporter (spouse claims the dependants exemption)

**Assumptions:** JOD 1,500; does not claim the dependants exemption.

| | Expected (hand) | Engine |
|---|---|---|
| Monthly exemption | 750.000 | 750.000 |
| Income tax withheld | 54.200 | 54.200 |

**Trace**

- Taxable pay this month = JOD 1500.000 = JOD 1500.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1500.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1500.000 = JOD 112.500 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1500.000 = JOD 213.750, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1500.000 − 750.000, rounded down = JOD 750.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 750.000 − 416.000) = JOD 33.400 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** Being married gives no exemption by itself. Only the personal exemption applies; the result equals a single employee’s.

**العربية:** الزواج وحده لا يمنح إعفاءً. يُطبق الإعفاء الشخصي فقط، والنتيجة مثل الموظف الأعزب.

## 13. Non-resident non-Jordanian employee

**Assumptions:** JOD 1,500; fewer than 183 days in Jordan; not Jordanian.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 112.500 | 112.500 |
| Monthly exemption | 0.000 | 0.000 |
| Income tax withheld | 175.200 | 175.200 |
| Warning raised | `non_resident_no_personal_exemption` | `non_resident_no_personal_exemption`, `ssc_wage_derived`, `ssc_ceiling_corroborated` |

**Trace**

- Taxable pay this month = JOD 1500.000 = JOD 1500.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1500.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1500.000 = JOD 112.500 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1500.000 = JOD 213.750, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 0.000 ÷ 12 = JOD 0.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1500.000 − 0.000, rounded down = JOD 1500.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 832.000 − 416.000) = JOD 41.600 _(JO-IT-002, Instructions Art. 3(أ))_
- 15% × (JOD 1248.000 − 832.000) = JOD 62.400 _(JO-IT-002, Instructions Art. 3(أ))_
- 20% × (JOD 1500.000 − 1248.000) = JOD 50.400 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `non_resident_no_personal_exemption` (review): Non-resident: no personal exemption (Art. 9 applies to resident natural persons). Confirm residency days. `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** No exemptions: 20.800 + 41.600 + 62.400 + 252 × 20% (50.400) = 175.200. Social Security still applies regardless of nationality.

**العربية:** لا إعفاءات: 20.800 + 41.600 + 62.400 + 252 × 20% (50.400) = 175.200. يُطبق الضمان بغض النظر عن الجنسية.

_Illustrative: depends on a rule or fact marked for confirmation._

## 14. Resident non-Jordanian employee

**Assumptions:** JOD 1,500; resident (183+ days); not Jordanian.

| | Expected (hand) | Engine |
|---|---|---|
| Monthly exemption | 750.000 | 750.000 |
| Income tax withheld | 54.200 | 54.200 |

**Trace**

- Taxable pay this month = JOD 1500.000 = JOD 1500.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1500.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1500.000 = JOD 112.500 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1500.000 = JOD 213.750, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1500.000 − 750.000, rounded down = JOD 750.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 750.000 − 416.000) = JOD 33.400 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** Residence, not nationality, gives the personal exemption: same as example 4.

**العربية:** الإقامة وليس الجنسية هي أساس الإعفاء الشخصي: مثل المثال 4.

## 15. Annual bonus paid in the month

**Assumptions:** JOD 1,500 salary + JOD 1,500 annual grant in the same month.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 112.500 | 112.500 |
| Income tax withheld | 354.500 | 354.500 |

**Trace**

- Taxable pay this month = JOD 3000.000 = JOD 3000.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1500.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1500.000 = JOD 112.500 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1500.000 = JOD 213.750, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 3000.000 − 750.000, rounded down = JOD 2250.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 832.000 − 416.000) = JOD 41.600 _(JO-IT-002, Instructions Art. 3(أ))_
- 15% × (JOD 1248.000 − 832.000) = JOD 62.400 _(JO-IT-002, Instructions Art. 3(أ))_
- 20% × (JOD 1664.000 − 1248.000) = JOD 83.200 _(JO-IT-002, Instructions Art. 3(أ))_
- 25% × (JOD 2250.000 − 1664.000) = JOD 146.500 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** The grant is added to the month (Instructions Art. 3): taxable 2,250 = 208.000 + 586 × 25% (146.500). It is excluded from the Social Security wage (Bylaw Art. 11).

**العربية:** تُضاف المنحة إلى الشهر (التعليمات المادة 3): الخاضع 2,250 = 208.000 + 586 × 25% (146.500). ولا تدخل في أجر الضمان (النظام المادة 11).

## 16. Overtime

**Assumptions:** JOD 1,000 salary + JOD 200 overtime.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 75.000 | 75.000 |
| Income tax withheld | 24.200 | 24.200 |

**Trace**

- Taxable pay this month = JOD 1200.000 = JOD 1200.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1000.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1000.000 = JOD 75.000 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1000.000 = JOD 142.500, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1200.000 − 750.000, rounded down = JOD 450.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 450.000 − 416.000) = JOD 3.400 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** Overtime is taxable (450 taxable: 20.800 + 3.400) but excluded from the Social Security wage.

**العربية:** العمل الإضافي خاضع للضريبة (الخاضع 450: 20.800 + 3.400) لكنه مستثنى من أجر الضمان.

## 17. Salary rises during the year

**Assumptions:** JOD 1,000 January to June, JOD 1,500 July to December; January wage 1,000 reported to SSC.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 75.000 | 75.000 |
| Income tax withheld | 54.200 | 54.200 |

**Trace**

- Taxable pay this month = JOD 1500.000 = JOD 1500.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1000.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1000.000 = JOD 75.000 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1000.000 = JOD 142.500, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1500.000 − 750.000, rounded down = JOD 750.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 750.000 − 416.000) = JOD 33.400 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**Annual check:** income JOD 15000.000, Article 11 liability by hand JOD 350.000. Withheld 6 × 12.500 + 6 × 54.200 = 400.200; liability 6,000 taxable = 350; 50.200 refunded on the return.

**English:** Each month is withheld on what it pays. SSC stays on the January wage for the year (Bylaw Art. 14).

**العربية:** يُقتطع كل شهر على ما يُدفع فيه. ويبقى الضمان على أجر كانون الثاني طوال السنة (النظام المادة 14).

## 18. Joins on 16 March (half month)

**Assumptions:** Monthly salary JOD 1,500; paid 750 for the half month.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 112.500 | 112.500 |
| Income tax withheld | 0.000 | 0.000 |

**Trace**

- Taxable pay this month = JOD 750.000 = JOD 750.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1500.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 1500.000 = JOD 112.500 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 1500.000 = JOD 213.750, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 750.000 − 750.000, rounded down = JOD 0.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**Annual check:** income JOD 14250.000, Article 11 liability by hand JOD 275.000. 750 + 9 × 1,500 = 14,250; taxable 5,250 = 250 + 25 = 275. Withheld 9 × 54.200 = 487.800, so 212.800 is refunded on the annual return.

**English:** Tax is on the 750 actually paid (nil). Social Security is on the full monthly wage: a fraction of a month counts as a month (Law Art. 21(D)).

**العربية:** الضريبة على 750 المدفوعة فعلاً (لا شيء). والضمان على الأجر الشهري كاملاً: كسر الشهر يُعتبر شهراً (القانون المادة 21(د)).

## 19. Salary above the Social Security ceiling

**Assumptions:** JOD 5,000 a month in 2026.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 279.975 | 279.975 |
| SSC employer (not deducted) | 531.953 | 531.953 |
| Income tax withheld | 854.500 | 854.500 |
| Net pay | 3865.525 | 3865.525 |

**Trace**

- Taxable pay this month = JOD 5000.000 = JOD 5000.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 5000.000, capped at the 2026 ceiling JOD 3733.000 _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 7.5% (old age, disability and death 6.5% + unemployment 1%) × JOD 3733.000 = JOD 279.975 _(JO-SSC-001, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 14.25% (old age 11% + work injury 2% + maternity 0.75% + unemployment 0.5%) × JOD 3733.000 = JOD 531.953, paid by the employer, not deducted _(JO-SSC-001, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 5000.000 − 750.000, rounded down = JOD 4250.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 416.000 − 0.000) = JOD 20.800 _(JO-IT-002, Instructions Art. 3(أ))_
- 10% × (JOD 832.000 − 416.000) = JOD 41.600 _(JO-IT-002, Instructions Art. 3(أ))_
- 15% × (JOD 1248.000 − 832.000) = JOD 62.400 _(JO-IT-002, Instructions Art. 3(أ))_
- 20% × (JOD 1664.000 − 1248.000) = JOD 83.200 _(JO-IT-002, Instructions Art. 3(أ))_
- 25% × (JOD 4250.000 − 1664.000) = JOD 646.500 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** SSC on the 3,733 ceiling only. Taxable 4,250: 208.000 + 2,586 × 25% (646.500).

**العربية:** الضمان على السقف 3,733 فقط. الخاضع 4,250: 208.000 + 2,586 × 25% (646.500).

## 20. Public-sector (civil) employee insured with SSC

**Assumptions:** JOD 1,000 a month; government department.

| | Expected (hand) | Engine |
|---|---|---|
| SSC employee | 65.000 | 65.000 |
| SSC employer (not deducted) | 130.000 | 130.000 |
| Income tax withheld | 12.500 | 12.500 |

**Trace**

- Taxable pay this month = JOD 1000.000 = JOD 1000.000 _(JO-CLASSIFY, Law Art. 2; Bylaw Arts. 10-11)_
- Contribution wage = JOD 1000.000 (below the ceiling JOD 3733.000) _(JO-SSC-020, Law Art. 20; Bylaw Art. 14)_
- Employee share 6.5% (old age, disability and death 6.5% + unemployment 0%) × JOD 1000.000 = JOD 65.000 _(JO-SSC-002, Law Arts. 48(B), 59(A)(2) or 71)_
- Employer share 13% (old age 11% + work injury 2% + maternity 0% + unemployment 0%) × JOD 1000.000 = JOD 130.000, paid by the employer, not deducted _(JO-SSC-002, Law Arts. 24(A), 42(1), 48(A), 59(A)(1) or 71)_
- Monthly exemption = JOD 9000.000 ÷ 12 = JOD 750.000 _(JO-IT-010, Instructions Art. 3(أ))_
- Taxable this month = JOD 1000.000 − 750.000, rounded down = JOD 250.000 _(JO-IT-002, Instructions Art. 3(أ); Law Art. 11 (rounded down to the dinar))_
- 5% × (JOD 250.000 − 0.000) = JOD 12.500 _(JO-IT-002, Instructions Art. 3(أ))_

**Warnings:** `ssc_wage_derived` (info): Contribution wage derived from this month’s fixed components. SSC uses the wage reported for January for the whole year (Bylaw Art. 14); record the reported wage to follow it exactly. `ssc_ceiling_corroborated` (info): Ceiling JOD 3733.000 is from the SSC announcement; Announced 14 May 2026 "for the current year"; applied from 1 January under Article 20(B). Confirm with SSC whether January to April 2026 contributions above JOD 3,668 were due retroactively. 2027 needs a new rule; until one is added, payrolls for 2027 get no SSC line and a warning.

**English:** Employee 6.5% (no unemployment insurance), employer 13% (no maternity or unemployment).

**العربية:** المؤمن عليه 6.5% (بدون تأمين التعطل)، وصاحب العمل 13% (بدون الأمومة والتعطل).

