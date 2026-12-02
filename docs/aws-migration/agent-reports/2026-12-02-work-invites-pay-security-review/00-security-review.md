# Security review: Work invites, leave emails and pay setup (munaxa-work#102)

- Date: 2 Dec 2026
- Requested by: the coordinator, for the thread "Make Munaxa Work usable for every role"
- PR: https://github.com/munaxa/munaxa-work/pull/102 (head `4d8eab3`)
- PR review: https://github.com/munaxa/munaxa-work/pull/102#pullrequestreview-6152666674
- Scope: read-only code review of Work and the Identity routes it calls (identity `main`). Nothing deployed, Testing stays off. Unit tests were not re-run here; CI on the PR runs them.

**Result: 0 Critical, 0 High, 0 Medium, 4 Low, 1 nit. [V] Clear to merge from a security point of view once the required checks pass.**

### What I checked and why it holds

**`POST /api/v1/identity/colleagues` (invite a colleague)**
- Gated on `identity.membership.manage` in Work, then Identity decides again as the caller with the administrator's own token (`organisation-accounts.service.ts` `add`): role must carry the Work prefix, self-assignment refused (`S2-2`), employee-login scope cannot use it to give anything but `work-employee`, account lookup is per tenant, a company sign-in domain owned by another organisation is refused, and an address in use in another organisation only joins with the person's own yes (ADR-0010). The invite therefore gives no power the administrator did not already have on the Roles screen.
- DTO is whitelisted and non-whitelisted fields are rejected; role key `^work-[a-z0-9-]{1,59}$`; display name refuses control characters; caller's own address and returned account id are refused.
- Work admission uses the account id Identity returned for this tenant, through the tenant-scoped dispatcher; a duplicate admission becomes `409 work.member_conflict`.
- Rate limiting goes through the same `roleCallFor` limiter as the role routes. Logs carry role and outcome, never the address.

**Member job link and portals (admin)**: calls the existing `identity.link-employment` and `identity.grant-portal` commands, which keep their own permissions (`identity.employment-link.manage`, `identity.portal.manage`), refuse the caller's own membership and refuse a job another login already holds. Not widened.

**Leave emails**: handlers run after commit inside the event's own tenant context; each read is one bounded service grant (`employment.employment.read`, `identity.employment-link.read`, `people.person.read` + `people.contact.read`) under `leave.notify`; nested grants are refused by the kernel. Templates carry no name, dates, reason or comment, only a link to `/team` or `/me`. Logs carry outcome and correlation id only. A failed send is swallowed and never turns a decision into an error.

**`ownDecision` on my-requests**: added only in `leave.my-requests` and `leave.my-request`, after the requester-only check (`employmentId === own`); the register and team views never get it (test asserts this). Decision rows are read with `tenant_id = $1`.

**Pay setup forms**: server actions call Compensation and Payroll commands with the signed-in user's token, so the API decides. Currency exponent is derived on the server from the code (keeps the earlier M-2 fix), amounts are bounded to 12 whole digits, the draft period id is regex-checked before it goes into a path, and the new plan requires one approval by somebody else.

### Low findings

**L-1. An invite to an address already active in this organisation gives a Work role silently.** When Identity answers `exists` (for example a School or Docs user of a shared organisation, or an existing employee login), the role is added and no email goes to the person. Unlike "Add employee login" there is no "already in use" refusal. The administrator could do the same from Roles, so this is not an escalation, but a typo in the address gives a role to the wrong colleague with no notice to anyone. Suggest: email the person when a role is added to an existing account, or show "this person already has a Munaxa account in your organisation" before giving the role.

**L-2. Leave emails fall back to the HR record address, which HR can edit.** HR roles hold `work:people:contact:manage` (earlier review R-1), so an HR user can point the notices for any employee or manager at any address, and Munaxa will email unverified external addresses. Impact is small because the templates hold no business content. Suggest: prefer only verified addresses, or accept and note it.

**L-3. No undo when Work admission fails after Identity gave the role.** `EmployeeLoginsService` undoes Identity's half on a Work refusal (S2-6); the colleague invite does not. A retry finishes the job, and the role is useless in Work until admission, so this is a tidiness gap.

**L-4. Approver comments are now shown to the employee, but approvers are not told.** The manager portal still labels the field "Comment (optional)", and comments written before this change were never meant for the employee. Suggest relabelling to "Note for the employee (they will see it)" in both languages, as the admin approval screen already says "Comment for the employee".

Nits: the invite form is rendered for anyone who can open Roles and access, even without `identity.membership.manage` (the API refuses, so it is cosmetic). The section could be hidden with `holds(profile, 'identity.membership.manage')`.

