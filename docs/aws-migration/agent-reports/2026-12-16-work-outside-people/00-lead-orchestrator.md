# Work admin: name an outside person and Remove from company (16 Dec 2026)

**Asked by:** Tamer (owner), 16 Dec 2026 09:40 UTC: "Fix that, show me first". He sent a screenshot of Users and roles where three sign-ins showed "(no name on profile)" and could not be found in Employees.
**Owner pick (card, 09:51 UTC):** "Build, keep test accounts". Build as shown; do **not** remove the two Testing demo-loader accounts.
**Result:** munaxa-work#180 MERGED `a441e50` (squash). Security review 0 C/H, 1 M and 3 L fixed, 0 open ([review report](../2026-12-16-work-outside-people-removal-security-review/)).

## What was wrong [V]
"Outside people" are sign-in accounts that have a Work membership but no person record or job. They are not in Employees, and they showed "(no name on profile)" under Users and roles. An admin could only End sign-in or take roles away. There was no way to name them or remove them. In Testing these were `payroll.approver.loader@example.test`, `work-demo-loader@example.test` (demo loader) and the owner's own `admin.tamer@munaxa.com`.

## What was built [V]
On the person's roles page (`/access/<membershipId>`), under the side card from #179, and shown only for outside people (no employee role, no employee number, no job), never on one's own page, and never once they have left:
- **Add a name / Edit name.** A pop-up for the name in English and in Arabic (both required). It saves Work's existing business profile (`PUT /identity/members/:id/profile`, `identity.profile.manage`). No employee record is created. It is hidden for administrators.
- **Remove from company.** A red button that first opens a confirmation pop-up (owner rule, 14 Dec). The pop-up lists their roles and asks for a reason, which goes in the audit log. It calls the new `POST /api/v1/identity/members/:membershipId/removal` (`identity.membership.manage`, which needs two-step). That route:
  1. Refuses, before anything changes, the caller's own account (`work.remove_self`), a protected account (`work.remove_protected`), an administrator (`work.remove_administrator`), and anyone with the employee role or a linked job (`work.remove_has_job`).
  2. Takes away every Munaxa Work role in Identity, one at a time. Identity's own rules apply to each role and Identity audits each one.
  3. Ends the Work membership with the new command `identity.remove-outside-member`, which keeps the reason, refuses oneself and anyone with a job, and closes portals and delegations through the existing handler.
  4. Reads the roles again and takes away any role given in the meantime.
  If Identity refuses partway, the membership stays as it was and the removal can be tried again.
- **Users and roles** no longer lists members whose membership ended.
- **Protected accounts:** the new config value `WORK_PROTECTED_ACCOUNTS` defaults to `admin.tamer@munaxa.com`. **[O]** Setting it *replaces* the default, so any value set must still include the owner's address.

The person's Identity account and their roles in other Munaxa apps are not touched.

## Mockups [V]
EN/AR mockups were shown to the owner before building. A few are in [mockups/](mockups/); all are in the project folder `designs/2026-12-16-work-outside-people/`.

## Tests [V]
CI was green on `2758092` (lint, typecheck, unit + API + admin tests, standards, images, mobile).
- `packages/modules/identity/.../identity-remove-outside-member.test.ts`: ends once, needs a reason, refuses someone with a job, refuses oneself, and returns not found in another tenant.
- `apps/api/src/identity/member-removal.spec.ts`: takes roles then ends; refuses an administrator, the protected owner, oneself and an employee before any change; keeps the membership if Identity refuses; takes away a role given during the removal; needs a reason and the permission.
- `apps/admin/src/access/outside-panel.test.tsx` and `routes.test.tsx`: who counts as outside, the pop-ups, no Remove for an administrator, oneself or an employee, Arabic with Munaxa in Latin letters, and removed people left off the list.

## Not done, by owner choice
- The two Testing demo-loader accounts were **not** removed.
