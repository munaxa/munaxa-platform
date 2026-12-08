# Work payroll: the accountant and legal items, built (Jordan)

- Date: 8 Dec 2026
- Asked by: Tamer, 8 Dec 08:10 UTC, on the gap audit
  [2026-12-08-work-payroll-accounting-legal-gaps](../2026-12-08-work-payroll-accounting-legal-gaps/):
  "Start building them all, when not sure don't invent but make a deep research and check twice for
  the information then apply".
- Repository: munaxa-work (and munaxa-identity for one role text). Six munaxa-work pull requests, each with an
  independent security review before merge. All merged to `main`.
- Not deployed. Testing was not changed by this work. Each new migration runs on the next deploy
  (CD runs migrations itself while Testing is up).
- Labels: **[V]** checked in the code or against a source we could read twice; **[U]** not
  verifiable by us, needs the company's accountant or lawyer.

## 1. Result

All 12 items of the pick-list are built, except the two official government file layouts. Those
are working lists instead, because the official SSC and ISTD upload formats are not published in a
form we could read (owner rule: do not invent). A Jordanian accountant still has to check real
cases before the first real payroll (B10).

## 2. What was built, by pull request

| Batch | PR (merge commit) | Items | What it does | Review |
| --- | --- | --- | --- | --- |
| 1 | work#128 (`597a779`), ADR-0090 | A1, A2, A3, A4, B1, B8 | Account codes per pay group, editable by `payroll.manage`. Journal books the employer's SSC share (14.25%) as cost, and SSC payable and tax payable as separate liabilities. *Payroll journal* Excel. 2027 SSC ceiling: January 2027 runs keep the 2026 figure (JOD 3,733) under a rule marked provisional, with a review warning on every affected line (SSC sets the new figure each year; no 2027 figure exists yet). Minimum wage JOD 290 (1 Jan 2025 to 31 Dec 2027): a wage below it is flagged, never changed. | [platform#383](../2026-12-08-work-payroll-journal-security-review/): 0C/H/M, 2L fixed |
| 2 | work#129 (`3c54abf`), ADR-0091 | B3, A6, part of B4 | Excel: *Income tax withheld* (one run), *Income tax for the year* (per person, up to 366 days), *Payroll cost by department* (gross + employer SSC per department and month). Working lists, not the ISTD forms. No national ID or SSC numbers in bulk files. | [platform#384](../2026-12-08-work-tax-cost-reports-security-review/): 0C/H/M, 2L fixed |
| 3 | work#130 (`61e47b5`), ADR-0092/0093/0094 | B5, B6, B7 | **Overtime** (owner 08:27 UTC: "pay the approved overtime but in separate line"): approved claims are paid by payroll on their own line, 125% on work days and 150% on rest days and holidays (Labour Law Art. 59). The hour is priced from the pay group's setting (owner card 08:55 UTC: HR picks fixed pay or basic; default fixed). A claim approved late is paid in the next run, never twice. **Unused annual leave on leaving** (Art. 63, our reading): fixed pay / 30 per 8-hour day. **End of service** (Art. 32): only for people outside SSC coverage (new SSC category, SSC Law Art. 4(B)); tax on any gratuity by service periods (to 2009 exempt, 2010-2014 half, from 2015 first JOD 15,000 exempt, rest 9%). | [platform#387](../2026-12-08-work-overtime-leaving-eos-security-review/): 0C/H/M, 1L + 2 follow-up Lows fixed |
| 4 | work#131 (`fb80dac`) | A7, B4, B9 | **Payslip PDF** on the admin site, the employee website and the Work app, to the owner's spec of 10:09 UTC (company logo, employee code, name, work site, position, days attended, month, department, hiring date, income, deductions, net to bank). **Yearly salary and tax statement** per employee (Instructions 2/2019 Art. 6: on request; it says it is not the approved form, which we could not read). **Pay audit** Excel: who changed which pay, who decided it, who calculated, approved and finalized each run. | [platform#388](../2026-12-08-work-payslip-documents-security-review/): 0C/H/M, 2L fixed |
| 5 | work#132 (`cd726c4`) + identity#73 (`21c27d4`), ADR-0095 | A8 | **Loans and salary advances** (owner card 10:05 UTC: "HR records loans, payroll deducts"). Own module. Instalments are deducted each run; the balance is what finalized runs actually took. Labour Law Art. 47(a): each instalment is at most 10% of the wage. A leaver's remainder also keeps the 10% limit on the final pay (owner card 12:19 UTC). Net pay never goes below zero. Loans need the salary viewer role. | [platform#389](../2026-12-08-work-loans-security-review/): 0C/H, 1M + 1L fixed |
| 6 | work#133 (`273243d`), ADR-0096 | A5 | **Bank transfer list.** Payroll keeps each employee's IBAN (versions, never edited, mod-97 and Jordan 30-character check). Finalize copies it onto the payment. *Bank transfer list* Excel (approver side, `payroll.payment`): Transfers sheet with CBJ purpose code 0203 (private sector salaries) for dinar payments, and a To check sheet for missing and changed accounts, with who recorded them and when. Nothing sends money. | [platform#390](../2026-12-08-work-bank-transfer-security-review/): 0C/H/M, 2L fixed |

## 3. Checked twice (sources)

- Overtime 125% / 150%: Labour Law No. 8 of 1996 Art. 59, two independent copies. [V]
- Advance instalment limit 10% of wage: Labour Law Art. 47(a), Ministry of Labour PDF and WageIndicator. [V]
- End of service Art. 32 and who owes it: two legal summaries plus Cassation 7750/2018 (an employer who pays SSC owes no gratuity). SSC Law Art. 4(B) exclusions. [V]
- Gratuity tax periods: Income Tax Law and Instructions, as in the 29 Nov payroll engine register. [V]
- Minimum wage JOD 290 to end of 2027: Ministry of Labour decision. [V]
- Jordan IBAN format: Wise and XE. CBJ purpose code 0203: CBJ purpose code list, and a second bank's copy. [V]
- 2027 SSC ceiling: not published (SSC set the 2026 figure on 14 May 2026). Treated as provisional, not guessed. [U]

## 4. Corrections to the gap audit

- The audit said there was "no audit viewer". The admin site already had an audit page
  (`apps/admin/src/audit`). What was missing was a pay-specific trail an auditor can download.
  That is the *Pay audit* report.
- The audit's B4 deadline for the annual list to ISTD ("within 3 months of year end") came from the
  handbook. This work did not confirm it against a primary source, so the accountant should confirm
  it. [U] The yearly statement per employee follows Instructions 2/2019 Art. 6 as far as we could
  read it.

## 5. Still open (owner or accountant)

1. **Official file layouts.** SSC monthly upload and ISTD monthly/annual lists: the accountant
   provides the current forms; Work then fills them. Today Work gives working lists with the figures.
2. **Professional sign-off (B10).** A Jordanian accountant checks tax, SSC, overtime, leave payout and
   end of service on real cases before the first real payroll.
3. **2027 SSC ceiling.** When SSC publishes it, replace the provisional rule and run correction runs
   for people paid above JOD 3,733.
4. **Payslip deduction labels in the app** (owner message 09:53 UTC: one-line labels, both in minus):
   waits for the owner to say "start fix".
5. Loans in a currency other than the pay result's currency are not deducted (a review warning is
   shown). Follow-up if a customer needs it.
6. Bank formats: each bank has its own upload template; the Transfers sheet has the usual columns to
   copy in. No bank's format is imitated.

## 6. Bank transfer list (work#133)

Merged as `273243d`. Security review ([platform#390](../2026-12-08-work-bank-transfer-security-review/)) of `c39aa7e`: 0 Critical, 0 High, 0 Medium, 2 Low, 4 Info.

- L-1: account holder and bank name accepted bidi overrides, zero-width characters and a leading
  `= + - @`. Fixed in `026907b`: refused in the app and by check constraints.
- L-2: the approver could see an account had changed but not who changed it. Fixed in `026907b`:
  finalize copies who recorded the account and when, and the To check sheet shows both.

Local checks on `026907b`: payroll module 99 tests, admin 1,057 tests, API payroll specs 60 with
Postgres, migration drift did not grow, constraints tested by hand against Postgres. CI green on
`453c2bf` (a lint-only fix after `026907b`); re-review 0 open.
