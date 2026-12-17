# Work: one full month for a new employee, end to end (November 2026)

Owner ask (Tamer, 17 Dec 2026): add a new employee, give him a position, working hours 8 to 5 with
Friday and Saturday off, clock in for the whole month, 1 annual day, 1 sick day, one 3-hour leave,
salary 1,000, then calculate his bank transfer for the month.

## Answer in one line

**Net pay 912.500 JOD, and every line matches the hand check to the fils.** But the month could not
be closed: **finalizing the payroll run is refused for any employee who has Social Security or tax
deducted**, so no bank transfer list and no payslip in the app. With a one-change local fix the run
finalized and the bank list came out right. Two more problems were found on the way (below). Nothing
was fixed in the code yet: that needs the owner's yes.

## How it was run [V]

- Work `main` at `64d2e28`, the real API (every module, every permission check, row-level security),
  real PostgreSQL 16, run locally in the build machine. **Testing (AWS) was not started.**
- Every step used the same API calls the screens and the phone app use, signed in as five people,
  each holding exactly the Work roles Identity gives them (`work-roles.json` from munaxa-identity):
  HR admin (org admin + HR admin + payroll admin + salary viewer), payroll approver, line manager
  Layla, company doctor, and the employee Omar (employee role only).
- The month was lived day by day: the app's clock was set to each moment (for example 08:00 Amman on
  2 Nov) and the employee pressed Clock in at that moment through `/me/attendance/events`, the same
  call as the phone app. Leave was asked for in the app and approved by the right people on the day.
- Scripts and raw outputs are in [`scripts/`](scripts/) and [`evidence/`](evidence/).

## What was set up (25-26 Oct, before the month)

| Step | Result |
| --- | --- |
| Company, Head office, legal entity "Munaxa Test Company" (JO) | done |
| Position "Accountant" | done |
| New employee Omar Test Haddad, **EMP-2026-000001**, starts **1 Nov 2026**, Accountant, full time, 40 h a week, manager Layla | done |
| Shift 08:00-17:00 with an unpaid lunch 13:00-14:00 (8 paid hours), rota Sunday to Thursday, Friday and Saturday off | done |
| "Add the usual leave types" (annual, sick, hourly), annual days 14 a year (21 after 5 years), 2026 leave year started | done |
| Salary 1,000.000 JOD basic from 1 Nov, entered by HR, **approved by the payroll approver** | done |
| Bank account (IBAN JO53 CBJO 0010 0000 0012 3456 7890 12), tax and Social Security profile: resident Jordanian, personal exemption only (no family certificate) | done |

## The month (November 2026: 22 working days, Sunday to Thursday)

| What | Days | Work's record |
| --- | --- | --- |
| Clocked in 08:00, out 17:00 | 19 days | 8 h worked each day |
| **Annual leave**, Tue 10 Nov (asked 5 Nov, manager then HR approved) | 1 day | approved, balance 2.34 earned, 1 used, **1.34 left** |
| **Sick leave**, Wed 18 Nov (asked that morning, doctor, manager, HR approved) | 1 day | approved, paid |
| **3 hours leave**, Mon 23 Nov 14:00-17:00 (asked 22 Nov, approved); clocked 08:00-14:00 | 1 day | 5 h worked + 3 h leave |
| Absences | 0 | 0 |

## Payroll, November 2026: Work vs hand check

| Line | Work | By hand | Match |
| --- | ---: | --- | --- |
| Basic salary (full month, joined 1 Nov) | 1,000.000 | 1,000 × 30/30 | yes |
| Leave deductions (annual, sick, hourly are all paid leave) | 0.000 | none | yes |
| **Gross** | **1,000.000** | | yes |
| Social Security, employee 7.5% | 75.000 | 1,000 × 7.5% = 75.000 | yes |
| Income tax | 12.500 | (1,000 × 12 − 9,000 personal exemption) = 3,000 taxable; 5% = 150 a year; ÷ 12 = 12.500 | yes |
| National contribution | 0.000 | only above 200,000 a year | yes |
| **Total deductions** | **87.500** | 75 + 12.5 | yes |
| **Net pay (bank transfer)** | **912.500** | 1,000 − 87.5 | yes |
| Company Social Security 14.25% (paid by the company, not from the salary) | 142.500 | 1,000 × 14.25% | yes |

Journal after finalize: debit salary expense 1,000.000 + company Social Security 142.500; credit
Social Security payable 217.500, tax payable 12.500, salaries payable 912.500. Balanced.

Payroll approver approved the run; HR (who calculated it) was refused approval (403), as intended.

### Bank transfer list (after the local fix) [V]

Made by the admin's own "Bank transfer list" report code ([English](evidence/bank-transfer-2026-11-en.xlsx),
[Arabic](evidence/bank-transfer-2026-11-ar.xlsx)):

| Employee | Name | IBAN | Amount | Value date | Purpose | Details | Check |
| --- | --- | --- | ---: | --- | --- | --- | --- |
| EMP-2026-000001 | Omar Test Haddad | JO53CBJO0010000000123456789012 | 912.500 JOD | 2026-11-30 | 0203 | Salary 2026-11 | First payment to this account |

## Problems found

### 1. Critical: a payroll run with tax or Social Security cannot be finalized [V]

The payroll approver presses Finalize and gets `payroll.rejection.accounting_unbalanced`. Without
finalize there is no bank transfer list, no payslip in the employee's app (`/me/payroll/payslips`
was empty) and no journal.

- Cause: finalize reads each result **without its deduction lines** (`results.forRun` fills
  `deductions: []`), then builds the journal from those lines. So the journal credits only the net
  (912.500) against the gross (1,000.000) and is refused as unbalanced.
- Since: 8 Dec 2026 (munaxa-work#131 `fb80dac`, journal built from the lines + balance check). The
  existing finalize test passes only because its employees have no deductions.
- Hits: every Jordanian employee (everyone pays Social Security), so every real run.
- Fix (tested locally, not committed): read the run's deduction lines at finalize, one small change
  ([patch](evidence/local-finalize-fix.patch)); a test with Jordan deductions should be added.

### 2. High: a shift with a lunch break asks for 1 hour less than it should [V]

The "New shift" screen saves 08:00-17:00 with a 13:00-14:00 break as work 08:00-13:00, unpaid break,
work 14:00-17:00. Attendance then takes the break off **twice**: it expects **7 hours a day instead of
8** (`expectedMinutes` 420; `packages/modules/attendance/src/domain/shift-time.ts`,
`expectedMinutesOf` subtracts the break from work segments that already leave it out).

- Effect seen: every normal day shows 1 hour of "overtime candidate" (19 hours this month), and the
  month shows 140 expected hours instead of 160.
- Effect expected but not tested [E]: someone leaving an hour early would show no missing time, so
  payroll would not deduct it. Overtime is paid only through overtime claims, so no extra money was
  paid this month.

### 3. Medium: existing staff get no annual days when the leave types are added mid-year [V]

"Add the usual leave types" starts the rules from today (here 25 Oct). "Start a leave year" for 2026
then gives days only to people whose job starts after that date. Omar (starts 1 Nov) got his days;
**manager Layla (working since 2025) got 0 annual days for 2026.** A new customer joining mid-year
would see this for all current staff.

### Smaller notes

- Sick leave from the usual types needs the **company doctor** first. HR cannot approve that step
  (`leave.rejection.not_your_approval_step`), so a company with no doctor would have sick leave stuck
  until HR edits the steps. Here a company doctor approved it.
- Omar's 2026 annual days: 2.34 (1,122 minutes) by days served (61 of 365), not exactly 14 × 2/12 =
  2.33. Two minutes; fine to leave.
- Sick and hourly leave balances read as negative ("-1 day", "-3 hours") because they have no yearly
  allowance; only a display point.
- Layla had no salary and was silently left out of the run (no exception or warning).
- Tax is withheld by the monthly method (month × 12). Omar earns only 2,000 in 2026, so over the year
  he owes 0 tax; the 25.000 withheld in Nov-Dec comes back through the yearly return. This is the
  usual Jordan method and matches the accountant's slips checked on 12 Dec.
- The phone app's Clock in always uses the time of the press (no backdating, owner rule), so a past
  month can only be tested this way (moving the clock) or by importing punches.

## Not done

- No code change merged; the three problems wait for the owner's go-ahead.
- Testing (AWS) stayed off. The busybox pin in the Dockerfiles must still be fixed before the next
  Testing image build (known, separate).
- Payslip PDF not rendered (the payslip data was read through the API and matches).
