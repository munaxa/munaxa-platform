# Re-review: munaxa-work#160 at `09353ee`

Date: 13 Dec 2026. Read-only; nothing merged or deployed by the reviewer.

## Fixes (commit `2f168f8`)

- **M-1 fixed.** When a change replaces an earlier period, the server now writes the earlier period's own end (or `open`) on the change under metadata key `superseded-ended-on`; any value a caller sends under that key is dropped. Payroll's stand-in copy of the last approved pay is cut at the earliest end recorded along the chain, and dropped if that end is on or before the change's start. Amendments now keep the end date of a time-limited item. New tests: a refused change to a time-limited allowance pays nothing after its approved end; an approved change stays time-limited. Rows written before this fix have no mark and behave as before (open), which is no worse than before.
- **L-1 fixed.** New whole-tenant count `countApprovedStarting` (tenant predicate, approved or no-approval rows only, start date inside the calendar month), shown on Home as "Pay changes this month".

## Addendum A: stand-in shown in the employee's own profile (commit `09353ee`)

New Identity query `identity.approval-cover-for-job` (needs `identity.delegation.read`): one job in, at most one stand-in job and the cover end out, only for the holder of that main job, scope `work.approvals`, not revoked, active at the given instant. It has no HTTP route; Leave asks it under a narrow service grant.

Leave "my profile" (`leave.read-own`) adds:

- `standingInFor`: the approvers the caller stands in for, found from the caller's own signed-in membership only, max 10, each with name and the cover end.
- `managerStandIn`: who decides for the caller's own line manager now (name and employee number only, no dates, no reason). The manager is worked out by the server from the caller's own job; the caller cannot ask about anybody else.

Result: **no new findings.** Info: `managerStandIn` carries the employee number as well as the name, the same as the existing `manager` field. Stand-ins still do not open sick notes (owner decision 13 Dec).

## Totals so far

0 Critical, 0 High, 0 open Medium, 0 open Low. Still to review on this PR: the app screens for stand-ins and the approval step time-limit editing (Addendum B).
