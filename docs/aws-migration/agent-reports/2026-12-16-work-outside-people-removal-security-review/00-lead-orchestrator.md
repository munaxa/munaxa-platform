# Security review: Work "Remove from company" and naming an outside person (munaxa-work#180)

- Date: 16 Dec 2026
- Reviewer: independent reviewer thread "Review outside people removal security" (read-only on the code)
- Builder: thread "Let admins manage outside people in Work"
- Change: [munaxa-work#180](https://github.com/munaxa/munaxa-work/pull/180), stacked on #179. Reviewed #180's own diff only
  (`claude/project-thread-26anvq..claude/project-thread-qe5oij`), first at `426973d`, fixes re-checked at `ad58cb1`.
- Labels: **[V]** verified in code, **[R]** recommended, **[O]** owner decision.

## Result

**0 Critical, 0 High, 1 Medium, 3 Low, 5 Info. After `ad58cb1`: 0 open Critical/High/Medium/Low.** The builder accepted the Info items.

## What was checked [V]

| Question | Answer |
| --- | --- |
| Who can remove | `POST /api/v1/identity/members/:membershipId/removal` needs `identity.membership.manage` (only `work-org-admin` holds it, identity `artifacts/work-roles.json`). Checked server-side in `member-removal.service.ts` and again by the `identity.remove-outside-member` command's permission. |
| Refused targets | Administrator (`work-org-admin`), employee role (`work-employee`), anyone with a linked job (checked in the service and again inside the end transaction, `membership-lifecycle.use-case.ts`), oneself, and protected accounts (after the fix). All are refused before any role is touched. |
| Tenant binding | Membership to account via `identity.member-platform-account` (tenant-scoped `byId` + row-level security); a membership of another org answers not found. Identity role calls use the caller's own token, so only the caller's organisation is changed. |
| Partial failure / retry | Roles are taken one at a time; a refusal stops before the end and leaves the membership active. A retry finds fewer or no roles and ends it. Identity `remove()` answers "not changed" for a role no longer held. Two racing removals: the second end is refused as already ended. |
| Ended member's access | Tenant middleware resolves only active memberships (`apps/api/src/tenancy/tenant.middleware.ts`), so an ended member cannot act in Work even if an Identity role remained. Role grants to a non-active membership are refused (`work.member_not_active`). |
| Audit | Identity audits each `authz.role.revoked`; Work logs each role change with the Identity correlation id and a `work.member_removed` line; the membership-ended event keeps the reason and request origin. |
| List | The admin list hides only `status === 'ended'`; active and suspended members still show. |
| Name edit | Existing `PUT /identity/members/:id/profile` (`identity.profile.manage`); React renders the name as text (no raw HTML); the business profile validates length and both languages. |
| Owner's account | admin.tamer@munaxa.com: see M-1. Test accounts: nothing in the change removes anyone automatically (owner chose to keep them in Testing). |

## Findings

### M-1 Owner account protected only by the administrator role (FIXED `ad58cb1`)
At `426973d` the only guard for admin.tamer@munaxa.com was "holds `work-org-admin`". Another administrator could take that role away
(Identity allows it while another administrator remains) and then press Remove. That breaks the owner rule that this account must never be removable this way.
**Fix [V]:** new setting `WORK_PROTECTED_ACCOUNTS` (`packages/config/src/environment.ts`, default `admin.tamer@munaxa.com`), checked in
`apps/api/src/identity/member-removal.rules.ts` `refusalFor` against the Identity sign-in email and account id before any role change. It refuses with `work.remove_protected`
even when the account holds no roles (test "refuses the protected owner account even with no roles left").

### L-1 Self refused only after roles were taken (FIXED `ad58cb1`)
The self check lived only in the end command. Identity's role `remove()` has no self rule (munaxa-identity `apps/api/src/organisation/organisation-roles.service.ts:435`),
and the service comment wrongly said it had. The administrator check covered it in practice.
**Fix [V]:** `isOwn` (context membership id or principal account id) refuses with `work.remove_self` before any role call; comment corrected.

### L-2 Role given during the removal survived on the ended member (FIXED `ad58cb1`)
A role granted between the roles read and the end stayed in Identity on an ended member. The person had no Work access, but Identity's last-administrator count could include them.
**Fix [V]:** after the end, roles are read again and leftovers are taken away (test "takes away a role given while the removal ran").

### L-3 Name edit could relabel an administrator or the owner (FIXED in the UI `ad58cb1`)
Holders of `identity.profile.manage` (HR) could rename any outside person, including administrators, to a misleading name. **Fix [V]:** Edit name is hidden for administrators.
The server route is unchanged and older than this PR (residual, accepted).

## Info (accepted)
- I-1 The list total only subtracts ended people on the current page (`apps/admin/src/access/api.ts:135`), so pages may show fewer rows. No active member is hidden.
- I-2 Saving a name is last-write-wins (no version), as before.
- I-3 The UI also hides Remove for employee-number sign-ins; the server relies on the `work-employee` role plus the job link.
- I-4 The `work.member_removed` log line has no actor id; Identity's events carry it.
- I-5 Two-step for `identity.membership.manage` applies only when `WORK_SENSITIVE_PERMISSIONS_MFA=required` (default `off`, owner decision of 1 Dec 2026 that two-step is optional). Setting `WORK_PROTECTED_ACCOUNTS` replaces the default list, so a deployment that sets it must keep the owner's address in it. If the cleanup call after the end fails, the membership is already ended and the leftover role stays (the person still cannot act).

## Not done
The reviewer does not merge munaxa-work#180. No live Testing change was made.
