# Why Yazan's payslip shows no income tax (Work, Testing, 13 Dec 2026)

Owner question (13 Dec 2026, during the owner test): "On Yazan payslip why there is no income tax deduction?"

## Answer

**[V] Not a bug. Yazan's pay is below his tax-free amount for the year, so the income tax is JOD 0.000.**

| Item | Per month | Per year |
| --- | --- | --- |
| Basic salary | 1,100.000 | 13,200.000 |
| Housing allowance | 220.000 | 2,640.000 |
| Transport allowance | 100.000 | 1,200.000 |
| **Gross (all taxable)** | **1,420.000** | **17,040.000** |
| Personal exemption (resident) | | 9,000.000 |
| Dependants exemption (family-status certificate on file) | | 9,000.000 |
| **Tax-free total** | **1,500.000** | **18,000.000** |
| Taxable income | 0 | 0 (17,040 is below 18,000) |
| **Income tax** | **0.000** | **0.000** |

Social Security is still deducted: 7.5% x 1,420.000 = 106.500. Net 1,313.500.

## What decides it

Yazan's payroll tax profile (version 1, recorded 5 Dec 2026) says: resident, Jordanian, private-sector
Social Security, **claims the dependants exemption, family-status certificate filed**. That gives
18,000 a year tax-free (Income Tax Law Art. 9). His yearly pay is 17,040, so nothing is taxable.

**[V] If the dependants exemption is removed** (no family certificate), only 9,000 is tax-free:
17,040 - 9,000 = 8,040 taxable; 5% on the first 5,000 = 250 and 10% on the next 3,040 = 304, so
554 a year = **46.167 a month**. So the "Dependants exemption" tick on his payroll profile is the
one setting that turns his income tax on or off.

## Evidence (read-only)

Read in Testing on 13 Dec 2026 ~09:00 UTC with a one-off `work-migrate` task (read-only
transaction, tenant set for org munaxa-group); nothing was changed.

- Employee: Yazan Qudah, EMP-2021-000004, active, started 7 Mar 2021 (the Work test person loaded 5 Dec).
- 6 payslips (Sep, Oct, Nov finalized 5 Dec; Dec calculated 6 Dec; Sep and Oct correction runs 9 Dec):
  every one has gross 1,420.000, an income tax line of **0.000**, SSC 106.500, net 1,313.500,
  and no payroll exceptions.
- The saved explanation on each payslip line: "Monthly exemption = 18000 / 12 = 1500; taxable this
  month = 1420 - 1500 = 0; income tax withheld this month: 0.000".
- These payslips were calculated with older rule packs (2026.11.29-1 and 2026.12.08-5), before the
  yearly-bracket tax of munaxa-work#154. **[V]** The new method gives the same answer
  (yearly 17,040 below 18,000), so recalculating will not change it.

## Nothing to fix

No code or data change was made or is needed. If Yazan is meant to pay tax in the test, HR untick
"claims dependants exemption" (or the certificate) on his payroll profile and calculate again.

## Follow-up: Reem (owner asked "What about Reem?", 13 Dec 08:56 UTC)

**[V] Reem pays income tax: JOD 3.500 a month.** Same read-only check.

- Reem Haddadin, EMP-2023-000004, active since 6 Aug 2023.
- Pay: basic 650 + housing 130 + transport 40 = **820 a month, 9,840 a year**.
- Payroll profile v1 (5 Dec): resident Jordanian, **no dependants exemption** (no family certificate),
  so only the personal 9,000 is tax-free.
- Taxable: 9,840 - 9,000 = 840 a year; 5% = 42 a year = **3.500 a month**. SSC 7.5% x 820 = 61.500.
  Net 820 - 61.500 - 3.500 = **755.000**. All 6 of her payslips show exactly this; no exceptions.
- The new yearly method (work#154) gives the same 3.500.

The difference from Yazan is the family exemption: Yazan has it (18,000 tax-free, above his
17,040 pay), Reem does not (9,000 tax-free, below her 9,840 pay).
