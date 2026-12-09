# Munaxa Work Payroll: independent read-only audit and findings challenge

- Date: 9 December 2026
- Repository: `munaxa/munaxa-work`, branch `main`, commit `c7a8b7bf8864b854221ccf015dc5103790c8647b` (PR #143, merged 9 Dec 2026). The local checkout was on `claude/project-thread-41v2c4`, which points at the same commit.
- CI on that commit: all 11 check runs `success` (Lint/Typecheck/Test/Build, Standards, Product isolation, Images, Mobile, api/admin/employee-portal/manager-portal/migrate).
- Payroll PRs in scope: #128 (journal, 2027 SSC ceiling, minimum wage), #129 (tax reports), #130 (overtime, leave payout, end of service), #131 (payslip PDF, tax certificate), #132 (loans), #133 (IBAN, bank list), #141 (loans licensing), #142 (owner fixes), #143 (payroll Overview page).
- Mode: read-only. No repository file was changed, no branch, commit or PR was created, nothing was installed into the repository, no database or AWS environment was touched. See section 9.

Severity scale: Critical = wrong money moves or law is broken for ordinary employees with no guard; High = wrong money or wrong statutory figure is realistically reachable through the normal UI; Medium = wrong under specific conditions, or a control gap a careful operator can work around; Low = cosmetic, rare, or advisory.

---

## A. Executive verdict

I partly agree with the previous auditor. Of the 11 findings, **5 are confirmed, 5 are partially confirmed and 1 is incorrect** (the overtime payslip message was already fixed on 8 Dec in PR #130, in English and Arabic).

The previous audit was directionally right that statutory review warnings are too weak and that currency handling can silently drop Jordanian statutory deductions. I proved finding 1 by running the real code: a Jordan employee paid in USD gets a payslip with **zero** SSC and **zero** income tax and no exception.

The previous audit **missed the two most serious defects** I found, both proven by running the module's own in-memory harness:

1. **Duplicate full payroll for a month that is already finalized (High).** After a run is finalized, pressing "Calculate payroll" again for the same month creates a "correction" run that recalculates everybody's **full** pay, not the difference. Once approved and finalized, it produces a second full set of payment instructions and journal lines. Both runs count in the reports. Probe: run 1 pays 912.500, run 2 pays 912.500 again for the same employee and month.
2. **A "reversal" run pays everybody again (High).** Reversing a finalized run creates a draft run of kind `reversal` with no lines. The next "Calculate payroll" picks that draft up and calculates it as an ordinary payroll with **positive** pay. Finalizing it creates new payment instructions. The database checks (`amount_minor >= 0`, `net >= 0`) mean real negating lines cannot be stored at all.

I also found several Social Security legal gaps that the previous audit did not cover, verified against the text of SSC Coverage Bylaw No. 14 of 2015 (Arts. 11 and 14): there is no minimum-wage floor on the contribution wage, the 5,000 JOD ceiling for people insured before 1/5/2010 is not modelled, and a recorded "January wage" has no year, so it silently carries into the next year.

The tax engine itself is good. Brackets, exemptions, the monthly withholding table, national contribution, SSC rates and the 2026 ceiling all agree with the sources I could verify. Of the 22 worked cases, 16 match my manual arithmetic to the fils, 1 matches approximately (end of service, method choice), and 6 differ because of the legal gaps described below. The money arithmetic is integer fils (BigInt) with half-up rounding, and the journal balances by construction.

**Final recommendation: Not ready until critical corrections are completed** (section I).

---

## B. The 11 previous findings

### Finding 1: Currency bypass

| Field | Content |
|---|---|
| Original claim | The Jordan adapter returns `undefined` for unsupported currencies, and the engine treats that as "no statutory rules". |
| Verdict | **Confirmed** (proven by execution) |
| Evidence | `packages/country-packs/src/jordan/country-rule-port.ts:56-58` returns `undefined` for any currency other than JOD with exponent 3. `packages/modules/payroll/src/domain/country-rule-application.ts:176-178` treats `undefined` as "accept the generic lines". `domain/payroll-calculation.ts:96-110` calculates each currency block on its own. `domain/payroll-group.ts:166-191` lets a group permit any well-formed currency, with no country check. Exchange rates are deliberately absent (`application/payroll-dependencies.ts:46-47`). |
| Actual behaviour | For a Jordan legal entity whose pay group permits USD, an employee paid USD 5,000.00 gets a result with gross 5,000.00, deductions 0, net 5,000.00 and **no exception** (probe P1). If one employee has a JOD basic and a USD allowance, the JOD block is taxed on the JOD part only, the USD part is untaxed and outside the SSC wage, and the two blocks are separate payslips. A JOD block with a wrongly entered exponent (for example 2) is also skipped silently. There is no conversion anywhere, so unsupported currencies are not rejected elsewhere either. |
| Impact | Under-withholding of income tax and SSC for anyone paid in a foreign currency, which is a legal liability for the employer (SSC 30% fine on real wages not declared, Law Art. 22(C); unremitted tax is treated as evasion, ITL Art. 66 per the pack's own notes). The payslip looks correct. |
| Correction | Make the adapter return a **blocker** (for example `jo_currency_not_supported`), not `undefined`, whenever the country is JO and the block is not JOD/3. Optionally refuse non-JOD currencies on pay groups of a JO legal entity at configuration time. If foreign-currency pay is a real need, add a controlled, dated exchange-rate input captured into the snapshot. |
| Severity | **High** |
| Confidence | High |

### Finding 2: Unsafe employee statutory defaults

| Field | Content |
|---|---|
| Original claim | The default Jordan profile assumes residency, nationality and private-sector classification. |
| Verdict | **Confirmed** |
| Evidence | `country-packs/src/jordan/profile.ts:64-70` (`DEFAULT_PROFILE`: resident, jordanian, no certificate, `private_sector`). It is used silently when no profile is recorded (`country-rule-port.ts:60-63, 131-135`). There is no warning for a missing profile anywhere (searched the whole repo). The comment at `profile.ts:60-62` says the default "can only over-withhold". |
| Actual behaviour | Family exemptions are safe: dependants are never granted without `familyStatusCertificateFiled` (`exemptions.ts:153-168`). But the residency default **under**-withholds for a non-resident: on 1,500 JOD the code withholds 54.200 instead of 175.200 (examples E5/E5b), and nobody is told. The `private_sector` default also deducts 7.5% SSC from someone who is public-sector, under a retirement law, or outside SSC. A recorded profile that no longer parses is correctly blocked (`country-rule-port.ts:137-155`). Profile validation itself is strict and good (`profile-document.ts:141-207`). Nationality only matters for a non-resident's dependants, so its default is harmless in practice. |
| Impact | Wrong tax exemption for non-residents (121.000 JOD a month in the example), and wrong SSC for non-private-sector staff, with no review signal. The code comment that the default can only over-withhold is false. |
| Correction | Treat "no JO profile recorded" as a blocking exception, or at least as a mandatory review item that must be acknowledged before approval. Make HR confirm residency and SSC category explicitly when an employee is hired. |
| Severity | **High** (silent under-withholding is reachable for every employee without a profile) |
| Confidence | High |

### Finding 3: Review warnings do not prevent finalization

| Field | Content |
|---|---|
| Original claim | Statutory review warnings do not stop finalization. |
| Verdict | **Confirmed** |
| Evidence | Warnings have three severities (`core/trace.ts:18-24`). Only `blocking` ones become exceptions (`country-rule-port.ts:111-124`). `review` codes are copied into each line's `statutory.warnings` array as codes only (`country-rule-port.ts:157-165`, `added-earnings.ts:257-260, 311, 336-339`), and `info` ones are dropped entirely (`country-rule-port.ts:158`). `approveRun` (`domain/payroll-run.ts:156-167`) checks nothing about warnings, and `finalizeRun` (`:176-196`) only checks `exceptionCount`. No command or column records an acknowledgement. |
| Actual behaviour | The system does distinguish "cannot calculate" (blocking, which stops finalization) from "check this" (review). But a review item, such as an outside-SSC person, a car-use allowance in the SSC wage, an end-of-service split assumption, overtime paid late, a non-resident, or a wage below the minimum, never needs an acknowledgement and never stops approval or finalization. |
| Impact | Items the pack itself says need legal judgement can be finalized unseen. |
| Correction | Persist review warnings per result in a run-level table. Require each one (or each code across the run) to be acknowledged by a named user with a comment before **approval**, and refuse finalization while any are unacknowledged. Keep blocking items as they are. |
| Severity | **High** |
| Confidence | High |

### Finding 4: End-of-service national contribution

| Field | Content |
|---|---|
| Original claim | End-of-service tax applies 9% but not the 1% national contribution. |
| Verdict | **Partially confirmed** |
| Evidence | `end-of-service.ts:54-55, 120-131` computes 9% on the taxable share and only sets `aboveNationalContribution` when the end-of-service taxable amount **alone** is above 200,000. `added-earnings.ts:336-339` turns that into a review warning (`end_of_service_national_contribution`, "add it by hand"). The income-tax rule note says the same (`income-tax-rules.ts:268-272`). |
| Law | ITL No. 34 of 2014 as amended by Law No. 38 of 2018, Art. 4(A)(13): 100% exempt for service to 31/12/2009, 50% for 2010-2014, first 15,000 for service from 1/1/2015, the excess taxed at 9%. Art. 11: national contribution 1% of a natural person's **taxable income** above 200,000. Source: ISTD English text of Law 38/2018. The law does not say whether the 9% end-of-service amount is added to other taxable income for the 200,000 test. That part is **unverified**. |
| Actual behaviour | The 9% tax is right, it is on its own line, and there is no double tax: `jo.end_of_service` is excluded from the monthly table (`payslip.ts:78-83`, `components.ts:247-258`). The 1% is never calculated. It is flagged only when the gratuity's own taxable part exceeds 200,000, so the case where salary plus gratuity crosses 200,000 is not flagged. |
| Impact | Very rare in practice: it needs a taxable gratuity or annual income above JOD 200,000. When it happens, it is under-withheld. |
| Correction | Get an ISTD or tax-adviser ruling on aggregation, then compute the 1% on the line, or turn the case into a blocking item. |
| Severity | **Low** |
| Confidence | Medium |

### Finding 5: Social Security contribution wage

| Field | Content |
|---|---|
| Original claim | The SSC contribution wage does not follow the January-wage and related rules. |
| Verdict | **Confirmed, with more gaps than the previous audit named** |
| Evidence | `payslip.ts:207-234`: if `ssc.reportedContributionWageMinor` is recorded it is used as is, otherwise the wage is the **current** month's recurring components (`country-rule-port.ts:224-247`), with an `info` warning that is filtered out before it reaches any screen (`country-rule-port.ts:158`). `profile.ts:48-53`: the reported wage has no year. `social-security.ts:170`: `min(wage, ceiling)` with no floor. `profile.ts:54-55` and `ssc-rules.ts:244-262`: the grandfathered ceiling is described as "insured before 15/10/2009 with a wage above 5,000" and blocks payroll when flagged. |
| Law (verified) | SSC Coverage Bylaw No. 14 of 2015 (amended 2016, 2019), Art. 14: contributions for a calendar year are on the January wage, and later changes are ignored unless backdated to January. A person who joins after January contributes on the wage of the month of joining. The contribution wage may not be below the Labour Law minimum wage (Art. 14(ج)(1)). Persons insured before **1/5/2010** whose wage did not exceed 5,000 have a **5,000** ceiling, and those already above 5,000 stay frozen (Art. 14(د)(1)-(2)). The general ceiling is 3,000 indexed each January, and the 2026 figure is 3,733 (SSC statement, Petra, 14 May 2026). Source: workershouse.org copy of the bylaw, Petra. |
| Actual behaviour | **January rule:** followed only if HR types the January wage into each profile. Otherwise a July raise changes SSC from July (E12: 97.500 instead of 75.000 employee, 185.250 instead of 142.500 employer). **Year:** a reported 2026 wage keeps being used in 2027 with no warning (E12c). **Joiner:** the full-month wage of the joining month is used, which matches Art. 14 and Law Art. 21(D). **Recurring allowances:** classified per Art. 10/11 (`components.ts`), correct. **Retroactive January change:** not modelled, manual. **Unpaid leave:** SSC stays on the full wage. I believe that is right for partial months, but a whole unpaid month produces a negative net and an exception, and the SSC "stop" treatment is not modelled (unverified). **Floor:** a 250 JOD wage gives SSC 18.750 instead of 21.750 on 290 (E6). **Pre-2010 ceiling:** an employee insured since 2005 earning 4,500 is capped at 3,733 instead of 5,000, so SSC is under-deducted by 57.375 (ee) and 109.013 (er) a month. Only the flagged case is refused, and its definition does not match the bylaw. |
| Impact | Systematic SSC errors in both directions, a 30% fine exposure on under-declared wages, and employer cost mis-stated. |
| Correction | Store the SSC contribution wage per employee **per year** (effective-dated), captured from the January payroll automatically and editable by HR. Block or flag when it is missing for the year. Floor the contribution wage at the minimum wage. Replace the 2009 flag with the bylaw's pre-1/5/2010 categories (≤5,000 → 5,000 ceiling, >5,000 → frozen wage). Confirm with SSC whether that provision survives the current law. |
| Severity | **High** |
| Confidence | High for the January, floor and year gaps; Medium for the pre-2010 ceiling (bylaw text read from a secondary copy, and its current application needs SSC confirmation) |

### Finding 6: Car-use allowance classification

| Field | Content |
|---|---|
| Original claim | The whole car-use allowance goes into the SSC wage, and the legal 5% or comparable-employee rule is not applied. |
| Verdict | **Confirmed, but the previous auditor's "5%" needs correcting** |
| Evidence | `components.ts:235-246`: `jo.car_use` has SSC treatment `unconfirmed`, so it is included in full (`payslip.ts:229-233`) with the review warning `ssc_treatment_unconfirmed` (`payslip.ts:215-222`). That warning is only raised when no reported wage is recorded. |
| Law (verified) | Coverage Bylaw No. 14 of 2015 Art. 11(B): a worker who uses a company or personal car for work against payment has added to the contribution wage an allowance **equal to the cash transport allowance paid to peers of the same grade** who do not use a car. If there are no peers, the **Corporation** may set it at **no more than 5%** of the contribution wage, excluding the car allowance. So 5% is a ceiling set by SSC when there are no peers, not an automatic rate. |
| Actual behaviour | For basic 1,200 and car allowance 150 where peers get 60, the code uses an SSC wage of 1,350 (ee 101.250, er 192.375). The law gives 1,260 (ee 94.500, er 179.550), so SSC is over-deducted by 6.750 from the employee and 12.825 from the employer each month. |
| Impact | Over-deduction from the employee, who is owed a refund, and higher employer cost. The warning lets the item be finalized unacknowledged. |
| Correction | Add a per-employee (or per-grade) "peer transport allowance" input, with SSC's decided amount as an alternative. Use it instead of the payment. Block (not just warn) when neither is supplied. |
| Severity | **Medium** |
| Confidence | High |

### Finding 7: End-of-service calculations

| Field | Content |
|---|---|
| Original claim | The end-of-service formula is not legally right for every category. |
| Verdict | **Partially confirmed** |
| Evidence | `end-of-service.ts:72-97`: Art. 32 pay is only produced for SSC category `outside_ssc_other` and only in the period the job ends, as last fixed monthly pay × calendar days ÷ 365. `labour-rules.ts` `END_OF_SERVICE_PAY` cites Labour Law Art. 32. A review warning `end_of_service_check` is raised (`added-earnings.ts:311`). An HR-entered gratuity suppresses the Art. 32 line, so there is no double pay (`added-earnings.ts:204-209`). |
| Actual behaviour | **Eligibility:** right in principle. Art. 32 applies to workers not subject to the SSC Law, and SSC-covered workers get no statutory gratuity. **Termination reason:** the law says "for any reason", and the code ignores the reason, which is consistent. **Last wage:** the full fixed pay is used. Commission or piece-rate workers need the 12-month average, which is not computed, only warned. **Service period:** calendar days ÷ 365 overstates by the leap days (E14: 22,142.466 against 22,125.000 by whole months, +17.466). "Actual service" excluding unpaid gaps is not computed, only warned. **Contract type:** fixed-term or part-time are not distinguished, not verified. **Annual leave settlement:** fixed pay ÷ 30 per day (`leaving.ts`), reasonable practice, and the law defines no daily wage. **Statutory exclusions:** none modelled. **Tax:** correct per ITL Art. 4(A)(13), with the split-by-days assumption flagged. |
| Impact | Small over-payments from leap days. Wrong amounts for commission earners and for people with unpaid gaps unless HR corrects them by hand. Every simplification depends on a review warning that does not block (finding 3). |
| Correction | Count years and months with the remainder as a fraction of a year (or ÷ 365.25, after confirming with Ministry of Labour practice). Compute a 12-month average when commission components exist. Take unpaid-leave gaps from Leave. Make `end_of_service_check` an acknowledged item. |
| Severity | **Medium** |
| Confidence | Medium (Art. 32 text not independently re-read. I relied on the pack's citation and general knowledge of the Labour Law.) |

### Finding 8: Multi-currency payroll Overview

| Field | Content |
|---|---|
| Original claim | The Overview hides currency totals or shows misleading amounts. |
| Verdict | **Confirmed** |
| Evidence | `apps/admin/src/payroll/overview.tsx:84-110` totals each currency separately, which is correct, but `overview-cards.tsx:171` (`current?.money?.[0]`), `:281` (`one.money?.[0]`) and `overview-actions.tsx` (`find((m) => m.statutory)`) display **only the first currency in alphabetical order**. |
| Actual behaviour | A month with JOD and USD results shows only JOD on the Net pay tile and in the recent-runs table. A group with EUR and JOD would show EUR only. Nothing says other currencies exist. The "change on last month" compares the same currency, which is right. Reports are per currency (`reports/pay-history.ts`). When results exceed the read limit (`pages.cut`), money is hidden, which is the safe behaviour. |
| Impact | The headline net pay understates the month. Combined with finding 1, the hidden currency is also the one without statutory deductions. |
| Correction | Show one value per currency on the tiles and in the table, or show a "+1 currency" marker that links to the breakdown. |
| Severity | **Medium** (Low if multi-currency groups are refused for JO, as recommended in finding 1) |
| Confidence | High |

### Finding 9: Bank payment status

| Field | Content |
|---|---|
| Original claim | The UI can say employees were paid when only payment instructions were prepared. |
| Verdict | **Confirmed** |
| Evidence | Finalization stamps `paymentPreparedAt = finalizedAt` (`domain/payroll-run.ts:189-195`). The Overview step logic (`overview.tsx:184-189`) treats that as "bank step done", so the fifth step "Pay the bank" shows a green tick the moment a run is finalized. Payment instructions only have statuses `prepared` and `reversed` (`domain/payroll-outputs.ts`, `PaymentInstruction.status`). There is no exported, submitted, executed or confirmed state anywhere. The employee payslip PDF says "Transferred to your bank account on {date}" / "حُوّل إلى حسابك البنكي بتاريخ" using the **planned** period payment date, whatever the payment method (`apps/employee-portal/src/payroll/payslip-document.tsx:141`, `apps/employee-portal/locales/en.json:315`, `ar.json:315`, `apps/mobile/lib/src/payroll/payslip_pdf.dart:41,270`, `apps/admin/locales/*.json` `payslipDocument.deposited`). The run page does say "Payment instructions are prepared only" (`run.tsx` RUN_BOUNDARIES). |
| Distinction in the product | finalized = yes; accounting output prepared = yes (same moment); payment instructions prepared = yes (same moment); bank file exported = not recorded; submitted = not recorded; executed by the bank = not recorded; confirmed = not recorded. |
| Impact | HR can believe salaries were paid because the step shows a tick, and an employee holds a document stating a transfer that may not have happened, may have happened on another date, or was cash. This matters for disputes and for Wage Protection evidence. |
| Correction | Add payment states (exported with who and when, released, confirmed or failed) and only tick "Pay the bank" on confirmation. Change the payslip wording to "To be paid by bank transfer on {date}" until payment is confirmed, and use the payment method actually configured. |
| Severity | **Medium** |
| Confidence | High |

### Finding 10: Outdated payslip overtime message

| Field | Content |
|---|---|
| Original claim | The payslip still says overtime is excluded. |
| Verdict | **Incorrect** (fixed before the previous audit's inspection, or it inspected an older commit) |
| Evidence | `apps/admin/src/payroll/payslip.tsx:177` renders `payroll.notice.noOvertime`, which now reads (EN) "Approved overtime claims are paid on their own lines: 125% on a working day, 150% on a rest day or holiday (Labour Law Art. 59)…" and (AR) "يُدفع العمل الإضافي المعتمد في بنود مستقلة…" (`packages/modules/payroll/locales/en.json:162`, `ar.json:162`). `git log -L` shows it was changed in 61e47b5 (PR #130, 8 Dec 2026). The old text was "Overtime is not verified…". No admin override exists. The employee portal and mobile payslips have no such notice and label the overtime lines correctly (`payslip_pdf.dart:51-52`). |
| Residual | The key is still named `noOvertime`, and the sentence is shown on every payslip, including non-Jordan groups and payslips with no overtime. This is cosmetic. |
| Severity | Low (cosmetic residual only) |
| Confidence | High |

### Finding 11: Payroll review warnings visibility

| Field | Content |
|---|---|
| Original claim | Administrators cannot see every statutory warning before approval and finalization. |
| Verdict | **Confirmed** |
| Evidence | Warnings are only shown on a single result's payslip page (`apps/admin/src/payroll/payslip.tsx:244-272`, `PayslipReview`). The run page, the results list (`results.tsx`), the Overview (`overview*.tsx`), the approval and finalize actions, and the reports show only `exceptionCount`. `info` warnings are dropped before storage (`country-rule-port.ts:158`), including `ssc_wage_derived`, `ssc_ceiling_corroborated` and `article_9_cap_applied`. When a payslip is blocked, its review warnings are discarded with it. **Jordan blocking exceptions are shown as raw keys**: the run page renders `t('payroll.exception.' + code)` (`run.tsx:244`), but none of the `jo_*` codes (for example `jo_ssc_ceiling_missing`, `jo_statutory_profile_unreadable`) exist in either locale. The fallback prints the key itself, and the English and Arabic `message` that the pack put in `detail` is never displayed. |
| Actual behaviour | For a 300-person run, an approver must open 300 payslips to find review items. Nothing is duplicated, because codes are de-duplicated per payslip. Things are lost (info, and warnings on blocked results) and easily overlooked. |
| Impact | Statutory judgement calls reach finalization unseen, and blocking problems are shown to HR as unreadable keys. |
| Correction | Add a run-level "To review" list (employee, code, sentence in EN/AR) on the run page, and a count on the Overview and the approval step. Render exception `detail.message` / `messageAr` when no translation exists. Together with finding 3, require acknowledgement. |
| Severity | **High** (Medium on its own, High together with finding 3) |
| Confidence | High |

---

## C. Additional discoveries (not in the previous audit)

| # | Finding | Evidence | Severity |
|---|---|---|---|
| N-1 | **Second full payroll for an already finalized month.** The period stays `open` after finalization, because period status is only moved by hand and the admin UI never closes it. "Calculate payroll" then creates a `correction` run that recalculates **full** pay, not the difference. Approving and finalizing it creates a second full set of payment instructions and journal lines. Reports count both finalized runs (`reports/pay-history.ts:35-44` only excludes `reversed`). Proven: probe P2 shows runs `[regular, finalized]` and `[correction, finalized]`, with payments 912.500 and 912.500. | `application/calculation.use-case.ts:157-185`, `apps/admin/src/payroll/actions.ts:36-65`, `domain/payroll-vocabulary.ts:68-76` | **High** (it needs a second person to approve, but nothing warns them it is a duplicate) |
| N-2 | **Reversal pays again.** `reverseRunHandler` inserts a `reversal` run in status `draft` with no lines (`finalization.use-case.ts:264-297`). `runFor` resumes any open `draft` run for the period, so the next "Calculate payroll" calculates the reversal run as an ordinary positive payroll, and finalizing it emits payment instructions. Proven by probe P3. The schema forbids negative lines (`payroll_*_line_amount_check amount_minor >= 0`, `net >= 0`), so a real contra run cannot be stored. | `calculation.use-case.ts:162-166`, migration `20260811090000_payroll` lines 427-431, 491, 541 | **High** |
| N-3 | **Reversed payslips still shown to employees.** `finalizedForEmployment` selects any result with `finalized_at` set, including reversed runs. The employee portal and app list them, as do tax certificate and yearly totals if they read the same path. | `infrastructure/result.repository.ts:68-81`, `application/self-service-queries.ts:100-117` | Medium |
| N-4 | **Contribution wage not floored at the minimum wage** (Bylaw Art. 14(ج)(1)). E6: SSC 18.750 instead of 21.750. | `social-security.ts:170` | Medium |
| N-5 | **Pre-1/5/2010 insured persons: 5,000 ceiling not modelled.** The flag describes a different population (before 15/10/2009, above 5,000). | `profile.ts:54-55`, `ssc-rules.ts:244-262` | Medium (needs SSC confirmation) |
| N-6 | **Reported SSC wage has no year** and silently carries into the next year (E12c). | `profile.ts:48-53` | High (part of finding 5) |
| N-7 | **`populationSize` and `populationDigest` are wrong for runs calculated across several calls.** `drive` only counts the employments covered in the last invocation. The admin calls in chunks of 50 batches × 500, so this happens above 25,000 people. The Overview shows "People in this run" from it. | `application/calculation-driver.ts:30-70, 155-162` | Low |
| N-8 | **Finalization reads at most 100,000 results.** Results beyond that get no payment instruction or journal line, silently. | `finalization.use-case.ts:133-142` | Low |
| N-9 | **Unpaid leave and loans are credited to the generic "deductions" liability account.** Unpaid leave is not a liability (it should reduce salary expense), and loan repayments should credit the loans receivable account. The journal balances but misclassifies. | `domain/payroll-outputs.ts` `accountingFor`/`liabilitiesOf` | Medium (accounting) |
| N-10 | **Loan cap uses gross before unpaid leave and before pack-added earnings**, so it is slightly off in months with unpaid leave or overtime. On leaving, the cap still limits recovery to 10% (documented as an owner decision pending). | `domain/payroll-calculation.ts:172, 178-204`, `domain/loan-deductions.ts:80-83` | Low |
| N-11 | **Monthly exemption rounding differs slightly from the ISTD monthly figures.** The code divides the annual total by 12 (for example 1,666.667). ISTD's table lists whole-dinar monthly amounts (750, 750, 83…), so the result can differ by 1 dinar of taxable pay, up to about 0.300 JOD of tax. | `income-tax.ts:117-120` | Low |
| N-12 | **Whole month of unpaid leave gives a negative net and an exception** (SSC on the full wage, zero pay), so the run cannot be finalized until HR intervenes. The SSC "stop" treatment is not modelled. | `payslip.ts`, `payroll-calculation.ts:261-263` | Low |
| N-13 | **No exception can be resolved or waived.** `resolved_at` exists in the schema but no command sets it. One blocked employee blocks the whole run's finalization, and the only remedy is fixing data and recalculating. This is safe, but operationally heavy. | `infrastructure/result-rows.ts:207-228` (no writer) | Low (operational) |
| N-14 | **The person who calculated can finalize.** Only approval is separated (`decided_by <> requested_by`). | `domain/payroll-approval.ts`, `finalization.use-case.ts` | Low |
| N-15 | **Reproducibility depends on code.** Rules are effective-dated, which is good, but a past run replays under the **current** code. The pack version is a string on lines, and the run stores the group's numeric `countryPackVersion`, not `JORDAN_PACK_VERSION`. | `pack-version.ts`, `payroll-run.ts` | Low |

Things checked and found sound: integer fils with BigInt and half-up rounding (`core/money.ts`); the journal balances per result before writing (`finalization.use-case.ts:207-217`); immutability trigger after finalization (migration and integration tests); one open run per period (`payroll_run_active_idx`); finalize serialised per tenant with an advisory lock and overtime double-pay recheck; RLS `app_protect_table` on all 17 payroll tables; self-approval forbidden in the domain and in a DB check; salary reading separated (`payroll.read` vs `payroll.read-result`); payslip self-service only shows the employee's own finalized results; IBAN snapshot on the payment instruction with a "changed since last run" flag; Arabic payslip text and RTL in the payslip documents (labels reviewed, not rendered).

---

## D. Jordan legal compliance matrix

"Verified" means I read the official or a primary text in this audit. "Corroborated" means secondary sources (PwC, EY, Deloitte, ISSA) agree. "Unverified" means I could not confirm it.

| # | Rule | Source and article | Effective | Category | Correct calculation | Implementation | Discrepancy | Confidence |
|---|---|---|---|---|---|---|---|---|
| 1 | Income tax brackets | ITL 34/2014 as amended by Law 38/2018, Art. 11(A) (ISTD text) | 1/1/2019 | Natural persons | 5/10/15/20% per 5,000, 25% to 1,000,000, 30% above | `income-tax-rules.ts` JO-IT-001 | None | High (verified) |
| 1b | Monthly withholding | Instructions No. 2 of 2019 (ISTD), Art. 3 | 1/1/2019 | Employees | Monthly table 416 bands 5/10/15/20%, 25% to 83,333, 30% above, on pay above monthly exemptions, not cumulative | JO-IT-002, `income-tax.ts:94-148` | Exemption /12 rounding (N-11) | Medium (corroborated via EY 2019; the ISTD .docx could not be downloaded through the proxy) |
| 2 | Personal exemption | ITL Art. 9(A)(1) | 9,000 from 2020 (10,000 in 2019) | Resident natural persons | 9,000 a year | JO-IT-010 | None. Default residency risk (finding 2) | High (verified) |
| 3 | Dependants and family | ITL Art. 9(A)(2)-(3), 9(B)(1), 9(D) | 2020 | Resident; non-resident Jordanian for dependants in Jordan | 9,000 dependants (one amount), +1,000 taxpayer, +1,000 spouse, +1,000/child up to 3, documented; cap 23,000; certificate required (Instructions Art. 5) | `exemptions.ts` | None found | High (verified) |
| 4 | Residency and nationality | ITL Art. 2 (183 days), Art. 9 | 2019 | All | Exemptions only for residents; non-resident Jordanian may claim dependants | `exemptions.ts:112-182` | Default assumes resident (finding 2) | High |
| 5 | National contribution | ITL Art. 11 (1% above 200,000 taxable) | 2019 | Natural persons | 1% × (taxable − 200,000); monthly 16,666 threshold in withholding | JO-NC-001/002 | Not calculated on end of service (finding 4) | High (verified annual); Medium (monthly) |
| 6 | SSC rates | SSC Law 1/2014 Arts. 24, 42, 48, 59; Bylaw 14/2015 Art. 12 | 2018 (fully stepped) | Private sector | Employee 7.5% (6.5 + 1), employer 14.25% (11 + 2 + 0.75 + 0.5) | JO-SSC-001 | None. Work-injury 2-4% firm rate not modelled (documented) | High (PwC, ISSA, bylaw) |
| 6b | Public sector | SSC Law Art. 71 | 2018 | Public civil insured with SSC | Employee 6.5%, employer 13% | JO-SSC-002 | Not independently verified | Medium |
| 7 | SSC contribution wage | Bylaw 14/2015 Arts. 10, 11, 14 | 2015 | Insured | January wage for the year; joiner's first-month wage; Art. 11 exclusions; car use = peers' transport (or SSC ≤5%); floor = minimum wage | `payslip.ts:207-234`, `components.ts` | Findings 5 and 6, N-4, N-6 | High (verified) |
| 8 | SSC ceiling | SSC Law Art. 20; Bylaw Art. 14(د); SSC statement 14 May 2026 | 2026 3,733; 2025 3,668; 2027 not published | Insured from 1/3/2014 | min(wage, 3,733); 5,000 for pre-1/5/2010 insured ≤5,000 | JO-SSC-020*, 2027 provisional | Pre-2010 ceiling (N-5) | High for 3,733 (Petra); Medium for pre-2010 |
| 9 | Hazardous occupations | Bylaw Art. 12 (from 1/3/2015); ISSA 2024 | 2015 | Hazardous occupations | Employer +1% | JO-SSC-010 | None | Medium |
| 10 | Minimum wage | Tripartite committee decision; Labour Law Art. 52 | 1/1/2025 to 31/12/2027 | Private-sector workers under the Labour Law; excludes non-Jordanian domestic workers and garment sector (own CBA) | JOD 290 | `labour-rules.ts` warning only | Exclusions not modelled (only a warning, acceptable); SSC floor missing (N-4) | High (Jordan Times, SSC statement) |
| 11 | Overtime | Labour Law Art. 59 | in force | Labour Law workers | ≥125% working day, ≥150% rest or holiday | `overtime.ts`, wage ÷ 30 ÷ 8 | Hourly-wage divisor is a practice, not law (documented) | Medium (Art. 59 not re-read here) |
| 12 | Annual leave on leaving | Labour Law Arts. 61, 63 | in force | Labour Law workers | Untaken days paid | `leaving.ts` (÷ 30) | None material | Medium (not re-read) |
| 13 | End-of-service gratuity | Labour Law Art. 32; ITL Art. 4(A)(13) | in force; tax 2019 | Workers outside SSC (pay); any gratuity (tax) | 1 month per year, pro rata; tax exempt/50%/first 15,000, rest 9% | `end-of-service.ts` | Leap days, commission average, gaps (finding 7); NC (finding 4) | High for tax (verified); Medium for Art. 32 |
| 14 | Loans and deductions | Labour Law Art. 47(A) | in force | Labour Law workers | An advance instalment ≤10% of wage | `loan-deductions.ts` cap shared across loans | Cap base (N-10). Other Art. 47 deduction limits (for example court orders) not modelled | Medium (Art. 47 not re-read) |
| 15 | Employer reporting | ITL Art. 12; Instructions Arts. 5, 6, 15; SSC Law Art. 22 | in force | Employers | Remit tax within 30 days; monthly and annual lists; SSC by the 15th of the next month; certificate copy to ISTD in 30 days | Tax lists and reports exist as working lists (`reports/tax-reports.ts`); no ISTD or SSC upload format | Official file formats not built (known open item) | Medium |
| — | Employee SSC deductible for income tax? | ITL text read: Art. 6(K) lets the **employer** deduct its contributions; nothing allows the employee to deduct theirs | — | — | Not deductible (as implemented) | `payslip.ts` taxes gross | None found | Medium |

Policy choices, not legal errors: hourly wage = monthly ÷ 30 ÷ 8; leave day = monthly ÷ 30; end-of-service tax split by days; loan cap shared across loans; 10% cap on final pay. Accounting conventions: N-9.

---

## E. Numerical validation (JOD, 3 decimals)

Method: every example was worked by hand first, then run through the **real** Jordan pack (`jordanCountryRules().apply`) from a scratch copy of `packages/country-packs/src` under `/tmp` (outside the repository) with Node 22 type stripping. Period November 2026, SSC ceiling 3,733, 2020+ exemptions, rates 7.5% / 14.25%. "Law" is my expected figure. Where it differs, the code figure is flagged.

| # | Case | Manual arithmetic | Law expected (SSC ee / tax / net) | Code actual | Match |
|---|---|---|---|---|---|
| E1 | Single Jordanian, 1,000 | SSC 1,000×7.5% = 75.000; taxable 1,000−750 = 250 × 5% = 12.500; employer 142.500 | 75.000 / 12.500 / 912.500 | 75.000 / 12.500 / 912.500 | ✓ |
| E2 | Married, certificate filed, dependants claimed, 1,500 | exemptions 18,000/12 = 1,500; taxable 0 | 112.500 / 0.000 / 1,387.500 | same | ✓ |
| E2b | Married, no certificate | only 750; 750 → 416×5% + 334×10% = 20.800 + 33.400 | 112.500 / 54.200 / 1,333.300 | same + review warning | ✓ |
| E3 | Married, 3 children, documented costs 1,500/1,000/3×1,000, 2,500 | 9,000+9,000+1,000+1,000+3,000 = 23,000 (cap) /12 = 1,916.667; 2,500−1,916.667 = 583 (floored); 416×5% + 167×10% = 20.800 + 16.700 | 187.500 / 37.500 / 2,275.000 | same | ✓ |
| E4 | Non-Jordanian resident, 1,500 | same as a Jordanian resident | 112.500 / 54.200 / 1,333.300 | same | ✓ |
| E5 | Non-resident non-Jordanian, 1,500 | no exemption: 20.800+41.600+62.400 + 252×20% (50.400) = 175.200 | 112.500 / 175.200 / 1,212.300 | same + warning | ✓ |
| E5b | Same person, **no profile recorded** | law as E5 | 112.500 / 175.200 / 1,212.300 | 112.500 / **54.200** / 1,333.300, no warning | ✗ (finding 2) |
| E6 | Below minimum wage, 250 | SSC wage floored at 290: 21.750; tax 0 | 21.750 / 0 / 228.250; employer 41.325 | **18.750** / 0 / 231.250; employer 35.625; review warning | ✗ (N-4) |
| E7 | Basic 800 + fixed transport 100 | SSC 900 → 67.500; 900−750 = 150 → 7.500 | 67.500 / 7.500 / 825.000 | same | ✓ |
| E8 | Basic 1,200 + housing 300 + transport 100 (fixed) + representation 200 + phone 50 | SSC wage 1,600 (representation and phone excluded, Art. 11(A)) → 120.000; taxable 1,850−750 = 1,100 → 20.800+41.600+268×15% (40.200) = 102.600 | 120.000 / 102.600 / 1,627.400; employer 228.000 | same | ✓ |
| E8b | Basic 1,200 + car-use 150, peers' transport 60 | SSC wage 1,260 → 94.500; employer 179.550; tax 1,350−750 = 600 → 20.800 + 184×10% = 39.200 | 94.500 / 39.200 / 1,216.300 | **101.250** / 39.200 / 1,209.550; employer 192.375 | ✗ (finding 6) |
| E9 | Basic 900, 10 h overtime on a working day | hourly 900/30/8 = 3.750; ×125%×10 = 46.875; SSC on 900 = 67.500; taxable 946.875−750 = 196 → 9.800 | 67.500 / 9.800 / 869.575 | same | ✓ |
| E10 | Basic 1,200, 5 unpaid days (200.000 deducted) | SSC on the full 1,200 (January wage) = 90.000; taxable 1,000−750 = 250 → 12.500 | 90.000 / 12.500 / 897.500 | same | ✓ (SSC partial-month treatment: Medium confidence) |
| E11 | Joins 16 Nov, 1,200 a month, paid 600 | SSC on the month-of-joining wage 1,200 = 90.000; tax 600 < 750 → 0 | 90.000 / 0 / 510.000 | same | ✓ |
| E12 | January wage 1,000, raised to 1,300 from July, no reported wage | SSC stays on 1,000 → 75.000 (employer 142.500); tax 550 → 20.800+13.400 = 34.200 | 75.000 / 34.200 / 1,190.800 | **97.500** / 34.200 / 1,168.300; employer **185.250**; no visible warning | ✗ (finding 5) |
| E12b | Same, January wage recorded | | 75.000 / 34.200 / 1,190.800 | same | ✓ |
| E12c | January 2027, wage 1,300 from January, 2026 reported wage 1,000 left in the profile | 2027 January wage 1,300 → 97.500 | 97.500 / 34.200 / 1,168.300 | **75.000** / 34.200 / 1,190.800; only "ceiling provisional" warning | ✗ (N-6) |
| E13 | Gross 1,000, loan A instalment 80, loan B instalment 50 | 10% cap = 100 shared: A 80, B 20 (B's 30 stays owed); net 912.500−100 = 812.500 | 812.500 | 812.500 by reading `loanLines` (not executed as a probe; the 8 loan unit tests that passed cover the cap) | ✓ (code reading) |
| E14 | Outside SSC, 1/3/2012 to 30/11/2026, fixed 1,500 | 5,388 days; Art. 32 = 1,500×5,388/365 = 22,142.466 (by whole months 14.75 × 1,500 = 22,125.000); split: 2012-14 share 4,257.534 (half taxable 2,128.767), 2015+ share 17,884.932 − 15,000 = 2,884.932; tax 9% × 5,013.699 = 451.233 | gratuity ≈ 22,125.000 to 22,142.466 (method); tax 451.233 | gratuity 22,142.466; EOS tax 451.233; monthly tax 54.200; net 23,137.033; 3 review warnings | ✓ tax, ≈ pay (finding 7) |
| E15 | 5,000, above the ceiling | SSC 3,733×7.5% = 279.975; employer 531.953 (531.9525 rounded half-up); tax 4,250 → 208.000 + 2,586×25% (646.500) = 854.500 | 279.975 / 854.500 / 3,865.525 | same | ✓ |
| E15b | Same person, insured since 2005, wage 4,500 | Bylaw Art. 14(د)(1): ceiling 5,000 → SSC wage 4,500 → 337.500 | 337.500 | 279.975 on 3,733 | ✗ (N-5, Medium confidence) |
| E16 | January 2027, 5,000 | 2027 ceiling not yet published | — | 3,733 used with review warning | acceptable, documented |
| E17 | January 2028 | no rule | must block | blocked `jo_ssc_ceiling_missing` | ✓ (shown to HR as a raw key, finding 11) |

Engine-level probes (in-memory harness, scratch copy of `packages/modules/payroll/src`):

| Probe | Result |
|---|---|
| P1 JO entity, group permits USD, employee paid USD 5,000.00 | 1 result: gross 5,000.00, deductions 0, net 5,000.00, 0 exceptions |
| P1b same in JOD 1,000 | gross 1,000.000, deductions 87.500, net 912.500 |
| P2 finalize, then Calculate again | correction run calculated, approved, finalized: runs `[regular, finalized]`, `[correction, finalized]`; payment instructions 912.500 **and** 912.500 |
| P3 reverse, then Calculate | the reversal run (same id) is calculated with gross 1,000.000 and net 912.500, then finalized with 1 payment instruction; runs `[regular, reversed]`, `[reversal, finalized]` |

---

## F. Production readiness

| Area | Assessment |
|---|---|
| Software engineering | Good structure: pure calculation core, effective-dated rules, typed money, strong tests (130 pack and 99 payroll unit tests pass), CI green. **Not ready** because of the run lifecycle defects N-1 and N-2. |
| Calculation accuracy | Tax and SSC arithmetic is exact where inputs are right (16 of 22 worked cases match exactly; the 6 that differ trace to the legal gaps, not to arithmetic). **Not ready** for real payroll until the SSC wage year, floor and car-use issues and the default profile are fixed. |
| Jordan legal compliance | Core rates and thresholds are right and sourced. Gaps are in the SSC contribution wage rules, non-resident defaults, foreign currency and end-of-service details. A Jordanian payroll professional's sign-off is still required (as the pack itself says). |
| Accounting readiness | The journal balances, accounts are configurable and employer SSC is costed. Unpaid leave and loans are misclassified (N-9), and duplicate finalized runs would double the books (N-1). Prepared only, with no posting, which is honest. |
| Security readiness | Good: RLS on every payroll table, separated salary permissions, self-approval blocked in domain and DB, immutability trigger, IBAN change flag, own-payslip isolation. Minor: the calculator can finalize (N-14). |
| Operational readiness | Weak: review items are invisible at run level, Jordan blockers show as raw keys, there is no payment confirmation, reversed payslips are visible to employees, and there are no official ISTD or SSC file formats. |

---

## G. Corrective action priorities (not implemented)

1. **Stop duplicate pay (N-1, N-2).** Refuse "calculate" for a period that has a finalized, unreversed run unless the user explicitly starts a correction. Make corrections compute **differences** against the finalized run, or require the original to be reversed first. Never let a `reversal` run be recalculated as a normal run. Generate its contra figures at reversal time, with a schema that allows them (a sign or direction column). Close the period on finalization.
2. **Currency (finding 1).** Block non-JOD blocks for JO entities.
3. **Statutory profile required (finding 2).** No profile means a blocking exception, or an acknowledged review item.
4. **Review warnings as acknowledged controls (findings 3 and 11).** Show a run-level list, require acknowledgement before approval, keep blocked-result warnings, and show `detail.message` for untranslated exception codes.
5. **SSC contribution wage (finding 5, N-4, N-5, N-6).** Use a per-year stored January wage, a minimum-wage floor and the pre-2010 ceiling categories, and confirm the latter with SSC.
6. **Car-use peers' allowance (finding 6).**
7. **Payment status (finding 9).** Add exported, released and confirmed states, honest payslip wording, and tick the bank step only on confirmation.
8. **Overview multi-currency (finding 8)** and **reversed payslips hidden from employees (N-3).**
9. **End-of-service refinements (findings 4 and 7)**, accounting classification (N-9), and the low items.
10. Before go-live: accountant and SSC/ISTD sign-off, official upload formats, and the 2027 SSC ceiling once published.

---

## H. Where I agree and disagree with the previous auditor

- **Agree (confirmed):** 1 currency bypass, 2 defaults, 3 warnings not blocking, 8 Overview currency, 9 payment status, 11 warning visibility.
- **Agree in part:** 4 (the NC is not computed, but it is flagged above 200,000, the case is rare, and aggregation with other income is legally unsettled, so Low not High); 5 (the January-wage problem is real, but the joiner and allowance handling is correct, and the bigger misses are the missing floor, the missing year and the pre-2010 ceiling); 6 (the problem is real, but the law's rule is the **peers' transport allowance**; 5% is only SSC's cap when there are no peers, so "apply 5%" would itself be wrong); 7 (eligibility and termination-reason handling are lawful; the errors are leap days, commission averaging and service gaps, all flagged but not blocking).
- **Disagree:** 10. The overtime message was already updated on 8 Dec (PR #130) in both languages.
- **Missed by the previous auditor:** N-1 and N-2 (duplicate payment, High), N-3 to N-6 (SSC legal gaps and reversed payslips), and the raw-key display of Jordan blockers.
- **Evidence insufficient:** the current application of the pre-2010 SSC ceiling; NC aggregation for end-of-service pay; SSC treatment of whole-month unpaid leave; Labour Law Arts. 32, 47, 59 and 63 were not re-read from primary text in this audit; behaviour against a real PostgreSQL database was not executed.

---

## I. Final recommendation

**Not ready until critical corrections are completed.**

The engine's tax and SSC arithmetic is careful and mostly right, and its security model is solid. But two lifecycle defects can pay a whole month twice through ordinary buttons, and several statutory inputs (currency, default profile, SSC wage year, floor and car use) produce wrong figures without any blocking signal. Items 1 to 5 in section G should be fixed and re-tested, and a Jordanian payroll professional should sign off before any real salary is paid with this module.

---

## 9. Final mandatory verification

1. **No source files modified.** `git status --porcelain` in `munaxa-work` returned 0 lines at the end; HEAD `c7a8b7b` unchanged; stash empty.
2. **No database or external environment changed.** No database was started or connected; no AWS, Testing or GitHub write call was made. Read-only GitHub API calls: check runs of `c7a8b7b`, merged PR list. One `git fetch origin main` updated only the local remote-tracking ref.
3. **No commits, branches or PRs created.** The checked-out branch `claude/project-thread-41v2c4` already existed when the session started and points at `main`; it was not created, changed or pushed by this audit.
4. **Git working tree status:** clean (`## claude/project-thread-41v2c4`, 0 changes).
5. **Tests executed.** Dependencies are not installed in the repository, and installing them was not allowed, so the official `vitest` runner could not be used. I copied the source to `/tmp/audit-run` (outside the repository), rewrote import extensions in the copy only, and ran the existing test files with Node 22 type stripping and a small `vitest`-compatible shim I wrote in `/tmp`:
   - `packages/country-packs/src/jordan/*.test.ts` (6 files): **130 passed, 0 failed**.
   - `packages/modules/payroll/src/domain/*.test.ts` and `application/*.test.ts` (12 files): **99 passed, 0 failed** (iban 5, domain 22, journal 12, domain lifecycle 12, bank accounts 5, application lifecycle 8, loans 8, overtime paid 4, payslip document 6, reconciliation 6, self-service 5, statutory profile 6).
   - These are the repository's own tests under a substitute runner, not the official toolchain. CI on the same commit reports all checks green.
   - My own probes (P1-P3, E1-E17) were scratch scripts in `/tmp`; no test file was created in the repository.
6. **Checks not completed:** PostgreSQL integration tests (`infrastructure/*.integration.test.ts`: concurrency, immutability, isolation, persistence, recalculation) were not run because there is no database; the API e2e specs (`apps/api/src/payroll/*.spec.ts`), admin UI tests and Flutter tests were not run; UI was reviewed in code, not rendered; the ISTD Instructions 2/2019 document could not be downloaded (proxy 403), so the monthly table is corroborated (EY) rather than read; Labour Law Arts. 32, 47, 59, 61 and 63 were not re-read from primary text; probes P2 and P3 ran on the in-memory stores, not on PostgreSQL (I found no database constraint that would stop them).

### Sources consulted

- ISTD, Income Tax Law No. 38 of 2018 (English): https://www.istd.gov.jo/ebv4.0/root_storage/en/eb_list_page/income_tax_law_no._(38_)_of_2018.pdf
- EY, Jordan clarifies withholding tax rules (Instructions 2/2019): https://globaltaxnews.ey.com/news/2019-5212-jordan-clarifies-withholding-tax-rules-on-employment-compensation-and-local-professional-services
- SSC Coverage Bylaw No. 14 of 2015 and amendments (workershouse.org copy): https://www.workershouse.org/ (page "نظام الشمول بتأمينات المؤسسة العامة للضمان الإجتماعي رقم 14 لسنة 2015 وتعديلاته")
- Petra, SSC says JD3,733 maximum wage for 2026: https://petra.gov.jo/webui/index.php/en/news/ssc-says-jd3733-maximum-wage-for-social-security-deductions
- Jordan Times, minimum wage JD290 2025-2027: https://jordantimes.com/news/local/jordan-boost-private-sector-minimum-wage-jd290-2025 and https://jordantimes.com/news/local/ssc-enforce-minimum-wage-compliance-across-kingdom-details-exemptions
- PwC tax summaries, Jordan other taxes: https://taxsummaries.pwc.com/jordan/individual/other-taxes
- ISSA country profile, Jordan (policies as of 1 Jan 2024): https://www.issa.int/sites/default/files/documents/2025-10/Jordan.pdf
