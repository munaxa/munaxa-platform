# Munaxa Work: building what the roles could not do (2 Dec 2026)

Owner request (Tamer, 2 Dec 10:48 UTC): "You should build the required to make the application work as supposed", following the role walkthrough in [2026-12-02-work-role-walkthrough](../2026-12-02-work-role-walkthrough/00-lead-orchestrator.md).

**Result:** finance can now run payroll end to end in the app and employees get payslips. Pay changes can be approved. HR can keep a person's profile up to date. New people no longer stay in Draft after their job starts. All of it is in [munaxa-work#98](https://github.com/munaxa/munaxa-work/pull/98), **merged 2 Dec 12:49 UTC as 3c11e47 after Tamer's yes**. **Nothing deployed. Testing was not started.**

## What was built

| # | Before | Now | Permission (already enforced by the API) |
|---|---|---|---|
| F26 | No button anywhere to calculate, approve or finalize payroll, so no payslip could exist | Payroll page: Calculate payroll for each open period. Run page: Recalculate, Approve, Finalize, Reverse with a reason. A form to define a deduction | `payroll.calculate`, `payroll.approve`, `payroll.finalize`, `payroll.reverse`, `payroll.manage` |
| F22 | 72 salary lines waiting for a decision with no way to give one | Approve and Reject on each pending pay change, and Approve all on the list | `compensation.approve` (Compensation still refuses self-approval) |
| F21 | Pay lines and payroll results showed identifiers | They show the person's name | none new |
| F11 | After adding a person, nothing could change their contact details, address, emergency contact or name | New person page with a form for each. Old values are closed with a date, never overwritten. Register names link to it | `people.contact.manage`, `people.address.manage`, `people.emergency-contact.manage`, `people.person.manage` |
| F3 | People stayed "New, not yet active" even after their job started | Starting a job also activates a person who is still in Draft. The person page offers Activate | `people.person.manage` |
| new | The People register and the "Give a job" list showed only the first 25 people, so the 26th person could never be given a job | Both read up to 100 people | none new |

No new permission and no sign-in change: every button calls an operation that already checks its own permission.

## Security review

Because the PR moves money and personal data, an independent review ran ([munaxa-platform#308](https://github.com/munaxa/munaxa-platform/pull/308)): 0 Critical, 1 High, 2 Medium, 5 Low. Fixed in 03a4762 and 1b205a9; the re-review found 0 Critical/High/Medium left.

- H-1: one approver could approve a two-approval pay change alone by pressing Approve twice. Compensation now refuses a second decision by the same approver, and a partial unique index (migration `20261202120000_compensation_one_decision_per_approver`, applied at the next deploy) holds it under concurrency.
- M-1: a crafted request could decide a change no longer pending, skipping the reversal date rule. Now refused.
- M-2: a hidden form field drove unbounded arithmetic that could freeze the admin server. The currency exponent now comes from the currency code on the server and the amount is bounded.
- L-4 and the re-review's N-1 were fixed too; the other Lows are accepted as noted in the review.

**Handed to another thread:** F5 (HR officer gives logins) and F23 (HR manager sees payroll and social security) need Identity role changes. The thread "Let HR give logins and see payroll" is doing them in a separate PR.

## Checked in the browser (local stack, demo company)

| Who | What | Result | Screenshot |
|---|---|---|---|
| Rania (payroll admin) | Calculate payroll, December | 24 results with Jordan social security 7.5% and income tax | [pay-01](shots/pay-01-rania-payroll-before.png), [pay-02](shots/pay-02-rania-run-calculated.png) |
| Khaled (payroll approver) | Approve, then finalize | Run approved and finalized | [pay-03](shots/pay-03-khaled-after-approve.png), [pay-03b](shots/pay-03-khaled-after-finalize.png) |
| Maya (employee) | Open her payslip in /me | Gross 760.000, deductions 54.500, net 705.500 JOD, with the explanation | [pay-04](shots/pay-04-maya-me-after-finalize.png), [pay-05](shots/pay-05-maya-payslip.png) |
| Khaled | Approve all pending pay changes | All 72 approved (database: 72 approved) | [pay-06](shots/pay-06-khaled-compensation-pending.png), [pay-07](shots/pay-07-khaled-compensation-approved.png) |
| Sami (HR officer) | Open Omar's profile, add a mobile, a home address and an emergency contact, activate him | All saved and shown, in English and Arabic | [per-01](shots/per-01-register-links.png), [per-02](shots/per-02-person-page.png), [per-03](shots/per-03-person-updated.png), [per-04](shots/per-04-person-arabic.png) |
| Sami | Add Nour (26th person), give her a job, start it | Before the fix she was missing from the list. After: job Active and person Active (database checked) | [per-05](shots/per-05-job-started.png) |

One more bug was found and fixed before commit: the person page header put a button form inside a paragraph, which made the browser re-render the page (React hydration error). It now uses a block element, and the error is gone.

## Checks

- Admin tests: 916 passed (new: payroll controls, person page)
- Typecheck, lint and the repository standards check: pass

## Still open

- The 24 demo people loaded into Testing on 2 Dec are all still "New, not yet active" with active jobs. HR can press Activate on each person's page; the fix only covers jobs started from now on.
- F5 and F23 are in the other thread.
- munaxa-work#98 is merged. Testing needs a re-pin to the new images, which needs Tamer's yes.
