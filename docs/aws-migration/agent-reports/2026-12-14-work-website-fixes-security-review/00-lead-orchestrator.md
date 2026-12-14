# Security review: Work website fixes of 14 Dec (munaxa-work#165)

- Date: 14 Dec 2026
- Scope: munaxa-work PR #165 (branch `claude/project-thread-wio40d`), head `36549ff`, 88 files
  (+1,636 / -887). Static review of the full diff; Testing not touched; nothing merged by the reviewer.
- Result: **0 Critical, 0 High, 0 Medium, 2 Low, 4 Info.** Lows sent to the builder thread to fix
  on the same branch.

## What was reviewed

1. **Delete a leave type**: `POST /leave/types/:id/retirement` (command `leave.retire-type`),
   `LeaveType.retire()`, `retireLeaveTypeHandler`, `openTypeThen` in request planning, admin
   `deleteLeaveType` server action and `TypeDelete` form.
2. **Usual setup on first visit**: `apps/admin/src/shell/usual-setup.ts` called from the admin
   `app/layout.tsx`; `addMissingUsualLeaveTypes` split out of the "Add the usual leave types" button;
   `POST /leave/claim-types/usual`.
3. **Column resize**: `apps/admin/src/shell/column-resize.tsx` (client-side, DOM styles).
4. Rest of the diff: Compensation views and shortcuts, Loans overview, breadcrumbs as links, side menu,
   `PersonName` initials, removed "Not covered on this screen" lists, locale strings.

## Verified [V]

- Retire is behind `leave.policy.manage` (same as revising a type); a unit test pins it.
- Tenant isolation: `types.byId` filters `tenant_id = transaction.tenantId`; `updateRow` updates
  `where id and tenant_id and version and deleted_at is null` (optimistic version, no cross-tenant write).
- A second delete is refused; a retired type is hidden from the employee type list
  (`self-service-queries` keeps `published` only) and refused for new requests.
- Usual setup runs only for a member holding both `leave.policy.manage` and `leave.policy.publish`,
  and every write goes to the API as that person, so the API decides each step (no new privilege).
- Cache key is the tenant id; the tenant is marked before the first await, so one process does not run
  it twice. Two admin tasks racing cannot make duplicates: unique indexes
  `leave_type_code_key (tenant_id, code, version_number)` and `leave_claim_type_code_key (tenant_id, code)`.
- A company whose types were all deleted is not set up again: the admin list includes retired types,
  and `missingUsualTypes` matches retired codes and names.
- Column resize only sets `width/min-width/max-width/table-layout` and appends an empty `span`; no
  HTML is built from data. The MutationObserver re-run is idempotent (skips titles with a handle).
- New links (`/compensation?view=`, `/loans?page=`, breadcrumbs) are built from fixed values and the
  rail; `view` is matched against a fixed list.

## Findings

### L-1 Requests already waiting on a deleted type can no longer be approved or sent

`openTypeThen` sits inside `planRequest`, which `replanStored` (replan.ts) also calls at every
approval (`decision.use-case.ts`) and when a draft is sent (`request.use-case.ts`). After a delete, a
waiting request of that type is refused `leave_type_not_published` on approval; only reject or cancel
work. This contradicts the stated rule "requests already made keep it" and leaves employees' requests
stuck. **Fix [R]:** check the retired status only for new requests (for example skip it when a stored
request is re-planned), or refuse the delete while requests of the type are waiting; add a test that
approves a request raised before the delete.

### L-2 A partly finished usual setup is never completed

When `addMissingUsualLeaveTypes` stops on a refusal (API restart mid-run, a racing second admin task
hitting the unique index, a rate limit), the tenant stays marked for the process, and after a restart
the company has some types so the "zero types" check never runs it again. The company keeps only part
of the usual types until someone presses "Add the usual leave types". **Fix [R]:** unmark the tenant
when the outcome is not ok, and treat "every existing type is a usual one and some are missing" as
still new.

### Info

- **I-1** The setup is a write during page rendering (a GET), so it also runs on link prefetch or a
  cross-site top-level link, and the audit shows the HR person who happened to open the page. Limited
  to manage+publish holders of a company with no types; same result as the button. Accepted by design.
- **I-2** The first visit waits for about 60 sequential API calls before the page draws. Consider
  `after()` from `next/server` so the page is not held.
- **I-3** A deleted type's rule stays published, so yearly accrual keeps adding days and the
  end-of-service payout still counts its balance. Probably right for Annual leave (earned days);
  owner call [O] if a deleted type should stop accruing.
- **I-4** `addMissingUsualLeaveTypes` is now exported from a `'use server'` file; even if reachable as
  an action, every step is checked by the API as the caller. No change needed.

## Not checked

Tests were not run locally (no dependencies installed); CI on the PR covers them. Behaviour on Testing
was not tried.
