# Independent security review: salaries seen only with the salary role

**Date** 3 Dec 2026 · **Type** read-only review, no app code changed, nothing deployed, Testing stays off
**Owner ask (Tamer, 3 Dec 2026, 13:07 UTC):** "I want the salary in all application have a special
role that no one can view unless he have this role, even the HR manager if he have not this role he
cant view the salaries."

**Reviewed**

| Repo | PR | Head | ADR |
| --- | --- | --- | --- |
| munaxa-work | #109 (branch `claude/project-thread-925j8m`) | `28999c6` | ADR-0088 |
| munaxa-identity | #68 (same branch) | `ecef0c0` | ADR-0017 |
| munaxa-school (scope check only, main) | none | `8254cd5` | none |

Labels: **[V]** verified in code, **[E]** estimated, **[R]** recommended, **[O]** owner decision needed.

## Result

**0 Critical, 2 High, 2 Medium, 3 Low.**

The core mechanism is sound [V]. `withSalaryRule` (`apps/api/src/identity/salary-permissions.ts`)
runs right after `grantsForSession` at both places Work turns a principal into request grants
(`tenant.middleware.ts:119`, `invitation-acceptance.controller.ts:129`); there is no third place in
production code (the only other `grantsForSession` caller is a spec fixture). It drops every
`compensation.*` and `payroll.*` grant (except `-own`), `letter.include-salary` and
`recruitment.offer.*` unless `compensation.salary.read` is usable, so the API refuses, `GET /session/me`
no longer lists them and the admin screens hide the pay menus and the home payroll card. Bounded
service grants that read pay (`letters.issue`, `payroll.calculate`, `payroll.reconcile`) are only
opened by operations that are themselves salary-bearing, so they cannot be reached without the role.
The mobile app and employee portal call only `/me/...` routes (own payslip, own letters).

Identity is also sound [V]: only `work-salary-viewer` carries the grant in production
(`work-roles.mjs` keeps it out of every module helper and out of the `-own` helper, and the transport
test pins it); Testing gives it only to the payroll preparer and approver personas. The
segregation-of-duties check treats `work:compensation:salary:read` as passive (it ends in `:read`), so
giving the salary role never trips or bypasses "nobody decides what they prepared". An administrator
cannot give the role to their own account (`self-assignment` refusal). HR's employee-login route
can give only `work-employee`.

Two-step: correct [V]. A holder of the role who signed in without the second factor has the pay grants
withheld with the role, so the refusal sends them to two-step; a person without the role is never told
two-step would show them pay (both cases covered by specs).

But the rule is **not yet complete**: two places still show salary figures to people without the
role, one in Work and one in School.

## Findings

### H-1 High: issued salary certificates show the salary to anyone with `letter.read` [V]

`letters.read-issued` (`packages/modules/letters/src/application/letters-queries.ts:223-240`) is
guarded only by `letter.read` and returns `substitutedValues`, which for a salary certificate include
the frozen monthly salary resolved by `LetterSalarySource`. The admin Letters screen shows those values
(`apps/admin/src/letters/api.ts:127`, `sections.tsx:271`).

- Production holders of `work:letter:read`: `work-hr-admin` **and `work-hr-officer`**. Neither needs the
  salary role to read it, so an HR manager or HR officer without the salary role opens any issued
  salary certificate and sees the salary. Testing: the recruiter persona also holds `letter.read`.
- The rule only gates *issuing* (`letter.include-salary`), not reading what was issued.

**Fix [R]:** in `readIssuedLetterHandler`, when the letter's template version `exposedFields` contains
`salary` or `payroll`, return `substitutedValues` only if the caller holds `letter.include-salary`
(which ADR-0088 already ties to the salary role); otherwise omit them so the screen shows its existing
"salary gated" notice. Add a spec: HR admin without the salary role gets no values for a salary
template and still gets them for an employment certificate.

### H-2 High: School shows staff salaries with no salary role at all [V]

The owner asked for this "in all application". PRs #109 and #68 cover Work only. Munaxa School stores
pay on each staff contract: `EmploymentContract.baseSalary`, `allowances` (name and amount) and
`benefits` (`prisma/schema.prisma:1400-1412`), returned by `GET /v1/employees/:employeeId/contracts` under
`hr:contract:read` (`contract.controller.ts:30-37`) and shown on the employee page contracts tab
(`apps/admin/.../tabs/contracts-tab.tsx:140-142`).

- Roles that see it today: `SchoolAdmin` (`'*'`), `Principal` and `HR` (`role-permissions.ts:127, 332`).
  There is no salary permission to withhold.
- Docs holds no salary data (searched). Control holds only plan prices for licences, not staff pay.

**Fix [R]:** add a School permission (for example `hr:salary:read`, plus a manage counterpart for
writing pay terms), held by a new dedicated role and **not** reached through `SchoolAdmin`'s `'*'`
(the wildcard must exclude it, or the school administrator sees salaries without the role, which is
the same thing the owner ruled out for the HR manager). Without it, strip `baseSalary`, `allowances`
and `benefits` from contract responses and refuse writes to them; hide the fields on the tab. Any
School export or payroll-preparation output that includes pay needs the same check.
[O] This widens the builder thread's scope from Work to School; the owner's wording covers it.

### M-1 Medium: job offers' proposed salary still returned under `recruitment.application.read` [V]

`recruitment.read-application` (`packages/modules/recruitment/src/application/pipeline-queries.ts:94-125`)
is guarded by `recruitment.application.read` and returns every offer through `offerView`, which carries
`proposedCompensation` (`recruitment-views.ts:182`). `recruitment.offer.read` is declared but no read
handler checks it, so dropping it under ADR-0088 changes nothing on this path.

- Production `work-hr-admin` holds `recruitment.application.read`; Testing recruiter persona too.
- The admin screen does not draw the figures (`recruitment/panel.tsx:37`), so this is an API-level
  disclosure (browser developer tools or a direct call), hence Medium rather than High.

**Fix [R]:** in `readApplicationHandler`, include offers (or at least `proposedCompensation`) only when
the caller holds `recruitment.offer.read`. Add a spec for an HR admin without the salary role.

### M-2 Medium [O]: HR can still reach one employee's own payslip by signing in as them

Since 2 Dec (owner decision, report `2026-12-02-hr-employee-logins-security-review`) HR officers and
HR admins can give an employee login or a one-time setup code, with an email to the organisation
admins each time. Whoever receives that code can sign in as the employee and see the employee's own
payslip and compensation (`payroll.read-own`, `compensation.read-own`, which ADR-0088 rightly keeps).
So an HR person without the salary role can still read an individual's pay by issuing a code for a
staff member with no email, at the cost of an admin notification and an audit line. Not introduced by
these PRs, but it is now a way around the new rule.

**Options [O]:** (a) accept it, relying on the admin email (current state); (b) let only holders of
the salary role, or administrators, give setup codes; (c) refuse an HR setup code for an employee
whose login has already been used (keeps onboarding working). Recommended: (c), with (a) as fallback.

### L-1 Low: deployment two-step lists do not include the new role

`work-salary-viewer` is privileged in Identity's default (`WORK_PRIVILEGED_ROLES`) and in
`.env.example`, but `munaxa-platform` `infra/aws/stack/envs/nonprod.tfvars` and `prod.tfvars` set
`mfa_privileged_roles` to the Control operator roles only (owner decision of 1 Dec: two-step optional
for customers), which replaces the default. Effect: sign-in does not ask a salary viewer for a second
factor, and giving the role does not need the administrator's re-authentication. Work still requires
two-step for pay grants (`WORK_SENSITIVE_PERMISSIONS_MFA` defaults to `required` and is not overridden),
so this fails closed: a salary viewer without two-step is refused pay and told to turn two-step on.
**[R]** Either add `work-salary-viewer` to both tfvars lists (so sign-in asks), or say in the role text
that the person must turn on two-step themselves.

### L-2 Low: unrelated Testing persona changes ride in work#109

`testing-personas.fixture.json` also moves leave approval to the HR records officer and removes
`leave.approve`/`leave.read` from the manager persona, and adds `people.read-own`. These match
identity#66 (already merged), so this is a sync, not a widening; note it in the PR body so a reviewer
does not read it as part of the salary rule.

### L-3 Low: overtime and reimbursement claim amounts are outside the rule

Leave claims carry an `amount` seen by the deciding manager and HR (ADR-0087). These are expenses, not
salary, so they are correctly outside ADR-0088; noted so the owner knows they remain visible.

## What was checked and is clean [V]

- Every Work module outside Compensation and Payroll: Employment and contracts ("no money"), People,
  Organization (headcount only, no budget), Career, Performance (snapshot refuses salary fields),
  Onboarding, Workflow (opaque subjects), Documents, Relations, Assets, Learning, Attendance.
- No raw SQL outside the pay modules reads pay tables.
- Letters: issue requires `letter.include-salary` before the salary source is asked; third-party
  verify returns no figure; self-service lists carry no values.
- Payroll dashboard, exports and imports are all `payroll.*`/`compensation.*`, so dropped.
- Notifications and emails carry no pay figures.
- Mobile app and employee portal: own data only.
- `isSalaryBearing` is a rule over module names; the spec pins the exact catalogue list (24 grants).

## Not done

No tests were run (read-only review). Findings H-1 and M-1 are from code reading of the exact handlers
and the role artifacts; each has a concrete spec suggested above for the fix.
