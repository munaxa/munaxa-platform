# Munaxa Work walked as six roles, in the browser (2 Dec 2026)

**Owner request (Tamer, 2 Dec 09:45 UTC):** walk through Munaxa Work as an org admin, an HR officer,
an employee, a manager, a finance manager and an HR manager, using only what the application shows
("don't add an employee if the button is not there"), and test changing an employee's department
and manager, checking both the screens and the database.

**Result in one paragraph.** HR set-up, hiring, leave, manager approval and the department/manager
moves all work end to end, and the database matched the screens. Eleven bugs were found that a
person would hit; ten are fixed in **munaxa-work#98** with tests (two of them 500 errors, one a
manager loop the app silently saved, one that kept every leave balance at 0, and one that hid
every employee's department). The biggest remaining gap is **payroll: finance cannot run payroll,
approve salaries or produce a payslip from the app at all** (F26), and the HR manager has no view
of salaries, deductions or social security (F23). Those are missing features, not bugs, and need
an owner decision on scope.

Labels: **[V]** verified in the browser or database, **[O]** owner decision needed.

## How it was run

- Local stack only, no AWS and **Testing not started** (owner said at 12:26 Amman time not to).
  munaxa-work main `1d6ea3a` and munaxa-identity main `0d0c0d5`, @munaxa/platform from main,
  PostgreSQL 16, Redis, the demo company (`--dataset demo`, 435 records). PR verified again on
  main `500dd5f`.
- Real sign-in through Identity for every person; accounts were invited by the org admin through
  the app and each person chose a password from the invitation email (local outbox).
- Playwright drove a real browser, desktop and phone width, English and Arabic. 111 screenshots
  taken; 44 are in [`shots/`](shots/).
- One action was not done: the payroll calculation is not offered anywhere in the app, so it was
  not run through the API either (the owner's rule: only what the app shows).

| Person (demo)  | Role in Munaxa Work            | What they tried                                                    |
| -------------- | ------------------------------ | ------------------------------------------------------------------ |
| Omar Haddad    | Org admin                      | Company settings, units, positions, logins and roles               |
| Sami Nassar    | HR officer                     | Add a person, give a job, start it, move department, change manager |
| Maya Azzam     | Employee                       | Profile, payslip, request, attendance, leave                       |
| Faris Odeh     | Manager                        | Approve leave, see the team                                        |
| Khaled / Rania | Payroll approver / payroll admin | Payroll periods, runs, compensation, payroll profile             |
| Lina Khoury    | HR manager (HR admin)          | Salaries, deductions, social security                              |

## What worked [V]

- Org settings saved and stored (`tenant_settings`); a new unit and position added.
  ([omar-organization-after-settings](shots/omar-organization-after-settings.jpg),
  [omar-setup-added-unit-position](shots/omar-setup-added-unit-position.jpg))
- Org admin cannot give himself a role (blocked), privileged roles ask for a fresh sign-in.
- HR officer added Hadi Fakhoury, gave him a job and started it
  ([sami-job-created](shots/sami-job-created.jpg)); viewing his national ID is audited.
- Employee leave request → manager approval → status back on the employee app; Arabic screens are
  right to left ([ar-maya-me-phone](shots/ar-maya-me-phone.jpg)).
- **Department and manager change:** the old period closed and a new one opened in
  `employment_assignment` / `employment_reporting_line`; /me, the old manager's and the new
  manager's /team pages changed at once, and a pending leave request moved to the new manager
  ([edge-01](shots/edge-01-maya-before.jpg) → [edge-02](shots/edge-02-maya-after-dept.jpg) →
  [edge-03](shots/edge-03-maya-after-manager.jpg), [edge-15](shots/edge-15-lina-team-pending-moved.jpg)).
- Self as manager is not offered; a future-dated manager change is stored as its own period;
  the payroll profile keeps versions.

## Bugs fixed in munaxa-work#98 [V]

Each has a test that fails without the fix; each was re-checked in the browser.

| #   | Severity | What a person saw                                                                                                         | Proof after fix |
| --- | -------- | ------------------------------------------------------------------------------------------------------------------------- | --------------- |
| F1  | High     | "Placement and manager" and "Contracts" on every job said "You do not have access", for every role, so nobody could see a department ([sami-hadi-job-tab](shots/sami-hadi-job-tab.jpg)) | [fix-01](shots/fix-01-placement-visible-and-prefilled.jpg) |
| F30 | Medium   | "Move to another department" form opened empty, so HR edited blind                                                         | [fix-01](shots/fix-01-placement-visible-and-prefilled.jpg) |
| F28 | Medium   | Department change dated before the current placement → "could not complete this just now" (500, nothing saved) ([edge-11](shots/edge-11-backdated-dept.jpg)) | [fix-03](shots/fix-03-backdated-department.jpg) |
| F32 | Medium   | Manager change dated between two later changes → 500 ([edge-16](shots/edge-16-manager-between-changes.jpg) before the fix). After the fix the four lines chain with no gap or overlap in the database | database rows checked |
| F33 | High     | **A manager loop that exists today was saved** (Lina → Maya while Maya → Lina) once a later manager change was scheduled. Found while re-testing. The loop check now covers every date the new line is in force | [fix-02](shots/fix-02-loop-refused-with-reason.jpg) |
| F29 | Medium   | Business refusals (manager loop, no placement yet) said "Someone changed this while you were working on it" plus a raw code ([edge-10](shots/edge-10-cycle.jpg), [edge-13](shots/edge-13-before-hire.jpg)) | [fix-02](shots/fix-02-loop-refused-with-reason.jpg): "This change could not be made. That change would make two employments report to each other." |
| F12 | Medium   | "Possible duplicates" list answered 500; People page silently said there were none                                         | integration test |
| F17 | High     | Employees and managers signed in to an empty admin home with nothing pointing at their own app ([maya-home](shots/maya-home.jpg), [faris-home](shots/faris-home.jpg)) | [fix-04 Maya → /me](shots/fix-04-maya-lands-on-own-app.jpg), [fix-04 Faris → /team](shots/fix-04-faris-lands-on-own-app.jpg) |
| F18 | High     | Every leave balance showed 0 although 14-21 days were granted ([maya-leave-request-zero-balance](shots/maya-leave-request-zero-balance.jpg)): nothing ever runs Leave's recalculation | [fix-05 button](shots/fix-05-leave-recalculate-button.jpg), [fix-06](shots/fix-06-leave-after-recalculation.jpg), [fix-07 Maya 96 hours](shots/fix-07-maya-balance-after-recalc.jpg); all 48 balances positive in the database |
| F2  | Medium   | "Person number" is required but its hint said "leave empty"; the browser blocked the form ([sami-people-new](shots/sami-people-new.jpg)) | hint corrected (en, ar) |

No sign-in or permission logic changed (the home redirect only chooses where to send someone; every
screen still asks the API), so no separate security review was requested. The "Recalculate
balances" button calls an existing endpoint that already requires `leave.manage`. Nothing deployed.

## Open: missing features and smaller issues

**Needs an owner decision [O]**

- **F26 Critical gap: payroll cannot be done in the app.** The Payroll screen says "Calculating,
  approving and finalizing payroll are not available from this screen yet"; Compensation has no
  approve button for the 72 pending salary lines (F22); no deductions are defined; so no payslip
  can be produced and the employee's payslip page stays empty ([khaled-payroll](shots/khaled-payroll.jpg),
  [rania-compensation](shots/rania-compensation.jpg)).
- **F23 gap:** the HR manager role has no view of salaries, deductions, social security or payslips
  ([lina-compensation](shots/lina-compensation.jpg)).
- **F5 gap:** only the org admin can give a new hire a login; the HR officer cannot.
- **F11 / F20 gap:** no person page for HR to edit a profile after creation; the employee app on
  main has payslips and leave but no profile, attendance or requests (munaxa-work#96 adds these).

**Smaller issues, not fixed here**

- F3 every demo person shows "Draft, Give a job" although their job is active.
- F21 Compensation lists salaries by a raw employment ID, not a name; payroll groups also show IDs.
- F4 raw dates, IDs and codes on several screens ("permanent", "01a2362b…").
- F31 after a manager change, the new manager sees the old manager's past decisions on that person.
- F14 a rate limit (429) shows "Munaxa Work isn't responding" instead of "wait a minute".
- F19 leave balance shown in hours ("96 hours") while leave is counted in days.
- F25 the fresh sign-in page mentions an authenticator app the admin does not have and loses the
  page to return to.
- F6, F7, F9, F15, F16, F24, F27: wording and labels (details in the PR description and the raw log
  kept with this thread).
- F13 Identity grants `work:people:read-own`, which Work main does not declare yet (munaxa-work#96).

## Links

- Fix PR: https://github.com/munaxa/munaxa-work/pull/98
- Screenshots: [`shots/`](shots/)
