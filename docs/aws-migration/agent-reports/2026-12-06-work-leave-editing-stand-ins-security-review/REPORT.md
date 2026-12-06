# Security review: Work leave type/rule editing and approver stand-ins

- Date: 6 Dec 2026
- Reviewer: independent review thread "Review leave editing and stand-ins security" (Claude)
- Scope: munaxa-work#123 at `206de6f` and munaxa-identity#70 at `f550276`
- Method: read-only code review of the diffs and the code they call (delegation domain, Workflow decision authority, Leave decision and team doors, persistence base repository, Identity role seed). No AWS call, nothing deployed, tests not run locally (CI ran; see "CI" below).
- Owner decisions checked against: stand-ins are set only by HR or the admin, never by the approver (6 Dec 11:03 UTC); leave types and rules are edited only by the org admin and the HR manager (`work-hr-admin`), the HR officer loses `leave.policy.manage` and `leave.policy.publish` (6 Dec 11:07 UTC).

## Verdict

**0 Critical, 0 High, 0 Medium, 5 Low, 6 Info. Clear to merge once CI is green.** Both owner decisions are enforced in code. The Lows can be fixed in the same PR or later; none opens a path across companies or to approving one's own leave.

## What holds (checked)

1. **Only HR manager and org admin set stand-ins.** `identity.approval-cover.manage` is held by `work-org-admin` and `work-hr-admin` only (artifacts/work-roles.json). Managers and HR officers do not hold it, so an approver cannot name their own stand-in. The grant is in the MFA-sensitive list.
2. **The new grant is narrow.** The cover handlers always use scope `work.approvals`; the caller cannot pass a scope. The HR manager still does not hold `identity.delegation.manage`.
3. **Workflow ignores this cover.** `decision-authority.ts` only honours delegations whose scope is in `DELEGABLE_SCOPES`; `work.approvals` is not there, so a stand-in cannot act for payroll or Workflow approvers.
4. **Withdrawal is limited to stand-ins.** `DELETE identity/approval-covers/:id` returns not found for any other scope, so the HR manager cannot revoke other delegations.
5. **Tenant isolation.** The approver and stand-in jobs are resolved through `activeForEmployment` filtered to the current tenant; `createDelegation` re-reads both memberships with tenant-scoped `byId`; `current`, `forDelegate` and `byId` all filter `tenant_id` in SQL (plus RLS). A job from another company gives "cover_needs_login".
6. **No self-approval.** `teamEmployments` removes the caller's own job after adding the covered team. The decide path still refuses `requestedBy == decider` and own employment, and the database constraint still refuses it.
7. **Two steps stay two people.** `already_decided_by_this_approver` (leave and claims) stops an HR manager who is also a stand-in from deciding both the manager step and the HR step on the same request.
8. **Dates and revocation.** The domain refuses delegating to yourself, an end before the start and a period that has already ended; validation caps cover at a year. The team audience asks Identity at every request at that instant (`forDelegate` filters by period and excludes revoked), so a withdrawn or ended cover stops working immediately.
9. **Stand-in reach is one level.** Only the absent manager's direct reports, at most 10 covered managers, same team page cap.
10. **Leave editing is behind `leave.policy.manage`.** PATCH type, PATCH policy limits and the two setup lists. Only org admin and HR manager hold it. Editable fields are limited: type name and document flag; policy per-request, per-year, consecutive caps, notice, backdate and document threshold. Unit, code, pay treatment, accrual, carry-over and leave year stay frozen. Superseded definitions are refused. Optimistic version check on update.
11. **Setup lists do not leak leave.** `GET leave/setup/types|policies` return only definitions, so the org admin sees no one's leave.
12. **The role seed removes grants.** `seed-work-roles.mjs` replaces the role's permission list (`on conflict ... set permissions = excluded.permissions`), so the HR officer's two grants are really removed on re-seed.

## Findings

### L-1 Cover days follow UTC, not company time (Low)
`approval-cover.use-case.ts` `startOf()` builds `YYYY-MM-DDT00:00:00Z`. In Amman (UTC+3 now, UTC+2 in summer time if it returns) a cover "7 to 14 Dec" starts at 03:00 on 7 Dec and ends at 03:00 on 15 Dec, local time. For three hours on the first morning the stand-in cannot act, and for three hours after the last day they still can.
**Fix:** convert the dates with the company's time zone (the organisation calendar already has one) or treat them as local Amman days.

### L-2 Cover is arranged on the chosen job but applied to the primary job (Low)
Arrange resolves the approver's membership from the chosen `approverEmploymentId`. The team audience then resolves the delegator membership's **primary** employment. For a person with two jobs where HR picks the non-primary one, the stand-in covers the other job's team (or none), and the HR list shows the primary job instead of the one HR picked.
**Fix:** refuse an approver or stand-in job that is not the person's primary job (simplest, and consistent with R-1 of the 2 Dec leave-steps review), or store the chosen job on the cover.

### L-3 Pending requests are checked against the new limits (Low)
The PATCH summary and comments say "requests made keep theirs". At approval, `permitted()` re-runs `planRequest`, which resolves the current policy and runs eligibility again. If HR lowers a cap or raises the notice period, requests already waiting become impossible to approve (approvers see a refusal); loosening a limit does not help requests already refused. Integrity and availability only, but HR is told the opposite.
**Fix:** either keep the wording honest ("waiting requests are checked again when decided") in the API summary and the admin screen, or check waiting requests against the limits they were made under. Owner choice; the first is a text change.

### L-4 No before/after record of a rule or type change (Low)
`reviseLimits` and `revise` overwrite the row; only `updated_by` and `updated_at` change and no event is collected. After a dispute ("the cap was 14 days when I asked") nobody can show what the limit was or who changed it from what to what.
**Fix:** collect a `LeavePolicyLimitsRevised` / `LeaveTypeRevised` event with old and new values (the outbox already carries other leave events), or add a small history table.

### L-5 A stand-in can open the covered team's leave documents (Low, owner call)
`attachment.use-case.ts` lets anyone whose `teamOf` includes the request open its document where no company doctor step exists (ADR-0086, owner decision for the direct manager). Stand-ins now pass `teamOf`, so a peer named as stand-in can open sick notes of the absent manager's reports. This matches the owner's rule taken literally ("decides the manager's step"), but sick notes are health data.
**Fix (if the owner wants it):** use the direct line only (`reportsOf(own)`) for document access and keep the widened team for lists and decisions. Otherwise record the decision in ADR-0086.

## Info

- **I-1 Upper bounds.** `ReviseLimitsBody` has `@Min(0)` but no `@Max`; a value above 2,147,483,647 reaches Postgres `integer` and gives a 500 rather than a 400. Add `@Max(2_000_000_000)` or a sensible cap (e.g. 366 days in minutes).
- **I-2 Stand-in without the Manager role does nothing.** Cover is accepted for a stand-in who lacks `leave.read-team`; requests then sit unanswered. Consider a warning on the screen or refusing the cover.
- **I-3 HR manager can name themselves.** The HR manager may make themselves stand-in for any manager (and so see that team's leave). Within the owner's rule (HR sets stand-ins) and audited as a delegation; point 7 above already prevents deciding both steps. Note only.
- **I-4 `MAX_COVERED` applies after the loop.** `coveredManagers` reads every cover's primary job before slicing to 10. Bounded in practice; slice `covers` first.
- **I-5 Deployment note.** The HR officer keeps `leave.policy.manage/publish` in an existing company until `seed-work-roles` runs for it **and Identity is restarted** (the seed script's own warning: role definitions are cached in process). Include both in the next Testing update.
- **I-6 CI.** `Lint · Typecheck · Test · Build` on work#123 `206de6f` failed at `pnpm format:check` (Prettier on `apps/admin/src/app/leave/setup/page.tsx`), so tests did not run in that job. Run Prettier and re-push; the merge rule needs it green.

## Hand-off

Findings were posted as review comments on munaxa-work#123 and munaxa-identity#70 and sent to the author thread "Polish Work admin attendance screens". The reviewer did not merge either PR.
