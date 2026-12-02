# Security review: HR gives employee logins, HR manager reads payroll

**Date:** 2 Dec 2026 · **Type:** independent, read-only code review · **Nothing deployed, nothing changed in AWS, Testing stays off**

| Pull request | Head reviewed | Scope |
| --- | --- | --- |
| munaxa/munaxa-identity#65 (ADR-0016) | `108d66c` | new grant `work:identity:employee-login:manage`, caller scope `employee-login`, `withinScope`, setup-code route, role changes under the organisation lock, `work-hr-admin` gets `work:payroll:read` + `work:payroll:read-result` |
| munaxa/munaxa-work#100 (ADR-0083 addendum) | `32e91d6` | permission `identity.employee-login.manage` on add / resend / withdraw / setup code / employment number and the Work commands; two-step reset stays on `identity.membership.manage`; admin card split |

Requested by the thread "Let HR give logins and see payroll", which fixes findings before merge. Background: walkthrough findings F5 and F23 in [2026-12-02-work-role-walkthrough](../2026-12-02-work-role-walkthrough/).

## Result

**0 Critical, 1 High, 1 Medium, 4 Low.** [V] = read in the code at the heads above.

What holds up [V]:

- **No path from HR officer to administrator.** The role routes (`organisation-roles.controller.ts`) and the two-step reset (`organisation-two-step.controller.ts`) still call `administrator()`, which only accepts the administration grant. `caller()` gives scope `administer` only to a holder of `work:identity:membership:manage`; a holder of the new grant alone gets `employee-login`, and only on the account and setup-code routes.
- **Role writes are decided under the lock.** `change()` takes `pg_advisory_xact_lock`, re-reads the caller's grants (`stillAllowed`), then for scope `employee-login` refuses any role key but `work-employee` and any target that holds another role (`withinScope`) before `work()` runs. Every `assign` and `remove`, including the ones `add` and `withdraw` make, goes through `change()`. A concurrent promotion therefore cannot slip between check and role write.
- **`withinScope` counts every role in the organisation**, any product, scoped or not (`listAssignments(tenantId, userId)`), so an HR officer cannot touch an administrator's, another HR officer's, a payroll user's or a Docs/School role holder's account.
- **No cross-organisation reach.** Every lookup is `tenantId`-scoped (`identityAccount` rows, assignments, numbers). Setup codes only go to logins with no email made by this product (`madeBy organisation-api:work:`), which cannot be linked to another organisation (ADR-0015), so a code can never reset a home credential used elsewhere. `completeProfile` only fills an empty name or language, so an existing account's profile is not overwritten.
- **Work side.** Every write route and the Work commands check `identity.employee-login.manage` (sensitive, so `work.mfa_required` without a second factor), Identity is asked first and decides again; Work's withdraw command runs only after Identity's withdraw succeeded. The two-step reset still needs `identity.membership.manage` and the reset button is hidden without it. Existing self/in-use guards (S2-2: caller's own address, caller's own account, an account somebody already uses, one login per employment) still apply.
- **Payroll scope for `work-hr-admin`.** Only `work:payroll:read` and `work:payroll:read-result`. Not `export`, `accounting` or `payment` (the full salary list and bank file stay with payroll), nothing that prepares or decides pay, so segregation of duties (`breaksSegregationOfDuties`) is unaffected. Both grants are in `work-mfa-sensitive-permissions.json`, so a second factor is required.

## Findings

### H-1 (High): an HR officer can attach a login they control to any employee who has no login yet, and read that person's payslips

`work: employee-logins.service.ts add` lets the caller pick **any employment** in the tenant and **any email address**; Identity creates a fresh account for that address with `work-employee`, and Work's `identity.add-employee-login` links it to the employment and opens the employee portal. The only refusals are: the caller's own address or account, an account already in use, and an employment that already has a login. Nothing ties the address to the person on the HR record. For a login with no email the setup code is handed straight to the caller (`POST /members/:id/setup-code`).

Scenario: an HR officer (who by role design "holds no payroll grant" and has no `compensation` read) adds a login for the finance director's employment, which has no login yet, using their own private Gmail, or with no email and asks for the setup code. They choose the password, sign in to the employee app as that person and see the home pay card and every finalized payslip (`payroll.read-own`), the profile, leave and letters; they can also clock in and file requests as them. It is audited (Work `add` record, Identity `account.created` with the officer as actor), but nobody is told.

Before this change only the organisation administrator, who already sees everything, could do this. For `work-hr-admin` the gain is smaller (they already read compensation and now payroll results) but impersonation still applies. Every employee without a login is exposed, which at rollout is most of the company.

**Fix (pick with the owner; (a) is the minimum before merge):**
- (a) For scope `employee-login`, Work requires the address to be one already on the person's HR record (work or personal email on the person), and refuses any other. The administrator keeps the free-form address.
- (b) For logins with no email, decide whether the HR officer may receive the setup code at all, or whether HR adds the login and an administrator issues the code. If HR keeps it, at least email the organisation administrators when a code is issued by HR (one line: who, for whom, when).
- (c) Optionally refuse scope `employee-login` for employments the owner marks as restricted (executives), or for people holding a payroll/compensation grant in Work data.

### M-1 (Medium): an HR officer can reset the password of any existing employee with no email, not only new hires

`identity: organisation-setup-code.service.ts issue` only refuses accounts that are disabled, have an email, were made by another product, are privileged or recently demoted, and (new) are outside `withinScope`. It does **not** refuse an account that has already chosen its password and is in use. A setup code is a password reset (`redeemSetupCode` → new password, all sessions end).

So an HR officer can, at any time, take over any working employee who signs in by number (drivers, cleaners, warehouse staff): issue a code, redeem it themselves, set a password, sign in as them. Same data as H-1 and the employee is locked out until an administrator helps. F5 only needs codes for new hires.

**Fix:** for scope `employee-login`, refuse a setup code when the account has already set its own password (e.g. `passwordUpdatedAt` later than creation, the same test as `unusedInvitation`) or has ever signed in; a forgotten password for an employee in use stays with the administrator. Add an integration test: HR code for a fresh no-email login allowed; for one that set its password, `403`.

### L-1 (Low): checks outside the lock, and redemption does not re-check the issuer's scope

`withinScope` in `issue` (setup code), `setEmployeeNumber`, `resend` and the start of `withdraw` runs outside the organisation lock, and `withdraw` revokes the outstanding invitation links (`revokeOutstanding`) before its role removal is re-checked under the lock. `redeemSetupCode` re-checks only "privileged" (review M-1 of 2 Dec), and `work-manager` is not privileged.

Scenario: an HR officer issues a code for an employee with no email; within the 72 hours an administrator makes that person a `work-manager`; the code still works, so the officer takes over a manager's account (team leave approvals). Also, a just-promoted account can lose its unused invitation link to a racing withdraw (nuisance only, the role removal itself is refused).

**Fix:** revoke a login's outstanding setup code whenever any role is given to it (or store the issuer's scope on the code and, for `employee-login`, re-run `withinScope` at redemption).

### L-2 (Low): an account holding no role at all counts as "within scope"

`withinScope` is `held.every(r => r === 'work-employee')`, which is `true` for an empty list. That covers former administrators demoted more than 30 days ago, invitations made without a role, and members whose access lives outside Identity roles. The HR officer can then set or clear their employee number and link them with `work-employee` (Work still refuses an account in use, and setup codes still need a Work-made no-email login, so no takeover found).

**Fix:** for every route except `add` of a brand-new account, require that the account **holds** `work-employee` (and nothing else), not merely holds nothing else.

### L-3 (Low): HR can now add an employee number to any employee who signs in by email

`PUT .../employee-number` is now open to scope `employee-login`. Every number given is another guessable sign-in name for lockout (review M-2 of 2 Dec, which made this opt-in by an administrator). Acceptable if intended; otherwise keep the "also sign in with their number" switch administrator-only.

### L-4 (Low, informational): what "HR manager reads payroll" really covers

`payroll.read-result` is every named person's pay, deductions, payslips and statutory profile (social security facts), for **everyone**, including the organisation administrators, payroll staff and executives, and for runs not yet approved. This matches the owner's F23 ask ("salary, deductions, social security"), and it is behind a second factor. Two notes for the owner: there is no per-group restriction in the payroll module (no "executive payroll" group HR cannot see), and reads of other people's results are not separately audited. No change needed for merge.

## Tests

Read only, not run. The PRs add Identity HTTP integration tests (HR officer adds/resends/withdraws, refused on role routes and two-step reset, refused on accounts holding another role, setup code scope) and Work `employee-logins.hr.spec.ts`. Missing and worth adding with the fixes: H-1 address-on-file refusal, M-1 in-use account refusal, L-1 promote-then-redeem.

## Not covered

No deployment, no Testing run, no AWS change. Payroll screens for the HR manager are not in these PRs (API grants only).
