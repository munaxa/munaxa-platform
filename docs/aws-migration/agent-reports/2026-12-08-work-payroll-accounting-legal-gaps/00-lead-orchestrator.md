# Work payroll: what the accountant and the legal side still need (Jordan)

- Date: 8 Dec 2026
- Asked by: Tamer, 8 Dec 06:21 UTC: "For the accountant and legal part in payroll, what is remaining in work?"
- Type: read-only gap audit. No code, AWS or Testing change. Nothing is built until Tamer picks (owner rule 2 Dec).
- Checked: munaxa-work `main` at `4fc5ef4` (work#127). Jordan law facts come from the verified register in
  [2026-11-29-jordan-payroll-engine](../2026-11-29-jordan-payroll-engine/) (files 01, 02, 05).
- Labels: **[V]** verified in code or source, **[U]** not verified, needs a Jordanian accountant or lawyer.

## 1. Short answer

The calculation side is strong: Work works out each person's salary, Jordanian income tax and Social
Security (both shares) automatically, with approvals, lock and payslips. What is missing is mostly what
happens **after** the calculation: files for the tax office, Social Security and the bank, a journal the
accountant can post as-is, and the year-end papers. Three legal items also need work: overtime pay,
end of service, and the 2027 Social Security ceiling (needed before the January 2027 payroll).

## 2. What already exists [V]

| Area | What is there | Where |
| --- | --- | --- |
| Monthly income tax | ISTD Instructions 2/2019 monthly table, exemptions (personal, dependants, extra, disability), 1% national contribution. Effective-dated rules with legal citations. | `packages/country-packs/src/jordan/income-tax*.ts` |
| Social Security | 7.5% employee and 14.25% employer, January-wage rule, ceiling 2025 and 2026, overtime/bonuses kept out of the SSC wage. | `jordan/ssc-rules.ts`, `social-security.ts` |
| Employee tax profile | Per-employee statutory profile (family status, exemptions, SSC category), append-only history, admin form. | work#74, work#77 |
| Pay run steps | Open period, Calculate, Approve, Finalize, Reverse; correction runs. A finalized run cannot be edited, only reversed (this is the "lock"). | `payroll-vocabulary.ts` period and run states |
| Approvals and history | Pay changes need approval; one approver cannot count twice; every row records who and when; reversals keep the original. | work#98 + review platform#308 |
| Unpaid leave | Unpaid leave days are deducted from pay automatically. | `domain/deductions.ts` |
| Payslips | On screen in the admin, the employee website and the Work app (with tax and SSC lines). | admin `payroll/payslip.tsx`, employee portal `payslips`, mobile `payslip_screen.dart` |
| Who sees pay | Only people with the salary viewer role (even HR manager). | work#109 |
| Excel reports | Payroll summary per run, social security per employee (employee and employer share), salary changes, overtime and reimbursement claims, monthly attendance summary. | work#127 |
| Journal lines | Each finalized run makes balanced debit/credit lines per employee and cost centre. | `domain/payroll-outputs.ts` |
| Payment list | Each finalized run makes one "pay this net amount" line per employee. Nothing is sent to a bank. | same file |

## 3. What is missing

### A. For the accountant

| # | Gap | Why it matters | Evidence [V] |
| --- | --- | --- | --- |
| A1 | **Journal the accountant can actually post.** Account codes are fixed placeholders (`payroll-expense`, `payroll-deductions`, `payroll-payable`); the accountant cannot map them to the company's chart of accounts. | Journal must use the company's real account numbers. | `apps/admin/src/payroll/setup-actions.ts` lines 30-32 |
| A2 | **Employer Social Security cost (14.25%) is not in the journal.** It is calculated but only gross, total deductions and net are booked. | Company expense and SSC liability are understated in the books. | `accountingFor` in `payroll-outputs.ts` |
| A3 | **Deductions booked as one lump.** Income tax, employee SSC, loans and other deductions all go to one account. | Tax payable and SSC payable must be separate liabilities (different payees, different deadlines). | same |
| A4 | **No journal download** (Excel/CSV) for the accounting system. Lines are only shown on screen. | Accountant needs a file to import. | admin `payroll/outputs.tsx` `AccountingSection` |
| A5 | **No bank salary transfer file.** Work stores no IBAN/bank account by design, so the payment list has no account numbers. | Salaries in Jordan are paid by bank transfer; some sectors must pay wages electronically [U]. | `payeeAccountRef` "null in this phase"; bank list dropped in work#127 |
| A6 | **No payroll cost report by department/cost centre over months** (only per run). | Monthly budget and cost tracking. | work#127 report list |
| A7 | **Payslip PDF**: payslips are screens only; no PDF to print, email or archive. | Employees and banks ask for printed payslips. | `result-queries.ts` "nothing here produces a PDF" |
| A8 | **Loans and salary advances**: a deduction type exists, but no loan with instalments and remaining balance. | Common in Jordan; HR must deduct by hand each month. | `loan_advance` source only |

### B. For the legal / compliance side (Jordan)

| # | Gap | Rule | Evidence [V] |
| --- | --- | --- | --- |
| B1 | **2027 Social Security ceiling.** The 2026 ceiling rule ends 31 Dec 2026; January 2027 payroll will stop with an error until the 2027 figure is added. | SSC Law Art. 20, ceiling set yearly. | `ssc-rules.ts` `effectiveTo: '2026-12-31'` |
| B2 | **Monthly SSC file** in the format the SSC e-services portal accepts (insured number, wage, shares). Today there is only our own Excel. | Contributions due in the first 15 days of the next month; 1% a month late interest. | handbook JO-SSC-032; work#127 |
| B3 | **Monthly income tax withholding list** for ISTD (employees, salaries, tax withheld) and a remittance summary. | Remit within 30 days of paying salary; monthly list the next month. | handbook JO-IT-040 |
| B4 | **Year-end papers**: annual list of salaries and tax for ISTD (within 3 months of year end) and a yearly tax certificate per employee. | Instructions 2/2019. | handbook JO-IT-040; nothing in code |
| B5 | **Overtime pay.** Approved overtime claims are not paid by payroll; HR types the amount by hand. No 125% / 150% rate. | Labour Law Art. 59: 125% on work days, 150% on rest days and holidays [U, confirm]. | `leave-claim.ts` "HR adds the money by hand"; `attendance_overtime` "unreachable" |
| B6 | **End of service.** Not calculated; the engine only warns `end_of_service_manual`. Needs the gratuity (where the contract or law gives one) and its tax (exemptions by service period, then 9%). | Labour Law Art. 32 [U]; Income Tax Law Art. 4 [V]. | handbook section on end of service |
| B7 | **Final settlement on leaving**: last salary to the leaving date exists, but unused annual leave is not paid out (the leave days are known, not used). | Labour Law: unused leave paid on leaving [U]. | `encashableMinutes` carried, not used |
| B8 | **Minimum wage check** (warn if a salary is below the legal minimum). | Jordan minimum wage [U, confirm current figure]. | not in code |
| B9 | **Audit view**: history is recorded, but there is no screen or export of "who changed which salary and who approved which run". | Auditors and the SSC inspector ask for it. | audit columns exist, no viewer |
| B10 | **Professional sign-off**: a Jordanian accountant should check the tax and SSC results on real cases before the first real payroll. | Owner action, not code. | 29 Nov report |

Also noted: military/security SSC categories and small-new-firm rules are not modelled (29 Nov report).

## 4. Pick-list for Tamer

Recommended first (needed for any real customer):

1. **2027 SSC ceiling** (B1). Small, and urgent: January payroll stops without it.
2. **Accountant journal** (A1 + A2 + A3 + A4): real account codes, employer SSC cost, tax and SSC as separate liabilities, Excel download.
3. **Monthly government files** (B2 + B3): SSC monthly file and ISTD monthly withholding list.
4. **Overtime paid by payroll** (B5): approved overtime claims become pay at 125% / 150%.
5. **End of service and final settlement** (B6 + B7).
6. **Year-end tax papers** (B4).

Next:

7. Bank transfer file (A5): needs a decision to store bank account numbers (IBAN) in Work, which is sensitive data.
8. Payslip PDF (A7).
9. Loans and advances with instalments (A8).
10. Audit view and export (B9).
11. Payroll cost by department over months (A6).
12. Minimum wage warning (B8).

Owner actions (no code): a Jordanian accountant checks real cases (B10); confirm the exact SSC portal and ISTD file
layouts with the accountant, because those formats are not published in a form we could verify.
