# Security review: Work payroll, pay approval and person screens (munaxa-work#98)

- Date: 2 December 2026
- Scope: munaxa-work PR #98, branch `claude/project-thread-7jujhl`, head `e4085a3`, files in `apps/admin`
  that move money or personal data, plus the Work API handlers they call.
- Requested by: thread "Make Munaxa Work usable for every role" (author thread fixes Critical, High
  and Medium before merging).
- Method: read-only code review. Every server action was traced to the API controller, the
  dispatcher handler's declared permission, the domain rule and, where relevant, the database
  constraint. Nothing was deployed, nothing was run against Testing, and no data was changed.
  One finding (M-2) was measured with plain Node.js on this container.

## Result

**0 Critical, 1 High, 2 Medium, 5 Low.**

The new screens do not decide access themselves. Every write goes to the Work API as the signed-in
person (`apps/admin/src/shell/api-write.ts`), and every API handler declares its own permission,
all of which are on the two-step (MFA) sensitive list. Payroll's separation of preparer and
approver holds. The person page shows only what People returns for the reader. The High and both
Mediums are about rules the API does not enforce (H-1, M-1) and one unbounded number in the admin
server (M-2).

| ID | Severity | Where | Summary |
|----|----------|-------|---------|
| H-1 | High | Compensation API `compensation.decide` (now reachable from the new Approve and Approve all buttons) | One approver can meet a plan that needs two or more approvals alone, by approving twice |
| M-1 | Medium | Compensation API `compensation.decide` | A decision is accepted on a change that is no longer pending, so an approved change can be turned to rejected after its effective date, bypassing the reversal rule |
| M-2 | Medium | `apps/admin/src/payroll/actions.ts` `minorOf` | `currencyExponent` from the form is used in `10n ** BigInt(exponent)` with no bound, before any sign-in check; one request can freeze the admin server for every customer |
| L-1 | Low | Payroll roles | The same person may approve, finalize and reverse a run (one role holds all three) |
| L-2 | Low | Compensation API | An approver may approve a pay change to their own job, when somebody else recorded it |
| L-3 | Low | `calculatePayroll` | Up to 20 sequential API calls in one request; a timeout at the load balancer invites a second press while the first still runs |
| L-4 | Low | `defineDeduction` | `deductionSource` is not limited to the four choices on the form (`statutory`, `unpaid_leave` accepted from a crafted post) |
| L-5 | Low | `approveAllCompensation` | Only the first refusal is reported, so refused rows (for example the approver's own requests) are not visible |

## What was checked and holds

- **API-side authorization for every action.** Each server action calls the API with the person's
  own credential and tenant selection; nothing is decided in the portal. Handler permissions:
  `payroll.calculate`, `payroll.approve`, `payroll.finalize`, `payroll.reverse`, `payroll.manage`
  (deduction definition), `compensation.approve` (decide), `people.contact.manage`,
  `people.address.manage`, `people.emergency-contact.manage`, `people.person.manage` (names and
  status). All are in `work-mfa-sensitive-permissions.json`. Buttons hidden by `holds()` are a
  convenience only; a crafted post is refused by the API.
- **Payroll preparer and approver.** `payroll.approve` refuses the person who completed the
  calculation (`self_approval_not_permitted`, `domain/payroll-approval.ts`). An approved run cannot
  be recalculated (`RUN_TRANSITIONS`: approved goes only to finalized, stale or calculated), and
  finalize needs an approved run with no exceptions. Seeded roles split the work:
  `work-payroll-admin` calculates and manages, `work-payroll-approver` approves, finalizes and
  reverses.
- **Compensation self-approval.** Refused in the domain and by a database check
  (`decided_by <> requested_by`).
- **Form field abuse.** The global `ValidationPipe` uses `whitelist` and `forbidNonWhitelisted`, so
  extra body fields cannot overwrite `commandName` or ids in the `...body` spread. `subjectKind`
  and `decision` are checked in the portal and again by `DecisionBody` (`IsIn`, `IsUUID`).
  `reasonCode` is matched by the portal and by `ReversalBody`. URL ids are encoded with `segment()`
  and checked by `ParseUUIDPipe`. `currencyExponent` is limited to 0 to 4 by `MoneyBody` at the API
  (but see M-2 for the portal).
- **Person page data.** The page reads `GET /people/{id}/profile` (`people.read-profile`,
  `people.person.read`), which omits sections the reader may not read and names them in
  `withheld`. The new page adds no other personal data source; `currentJobs()` reads employments as
  the reader.
- **Starting a job activates a Draft person.** `activateDraftPerson` reads and patches as the
  caller, only from `draft`, so it cannot widen anyone's reach; without `people.person.manage` the
  patch is refused and ignored.
- **Page size 25 to 100.** Reads are the same permission-checked list endpoints; nothing new is
  exposed.
- **CSRF and redirects.** Server actions rely on Next.js's Origin check, and session cookies are
  `SameSite=Lax`, `HttpOnly`, `Secure`. Every redirect goes through `withFlash` and `safeReturnTo`
  (same-origin path only), including the run page returned after calculation.
- **Tenant isolation.** Payroll, Compensation and People repositories filter by the transaction's
  tenant; a run, subject or person id from another organisation is "not found".
- **Known and accepted.** HR can add an address to an employee's record and then invite it
  (R-1 of the HR logins review); the person page makes this easier to do but the owner's guard
  (admins emailed on every HR login) still applies. Not re-raised.

## Findings

### H-1 High: one approver can satisfy a multi-approval plan alone

**Where:** `packages/modules/compensation/src/application/decision.use-case.ts`
(`decideCompensationHandler`), `domain/approval.ts` (`approvalDecision`, `stateFromChain`).
Reached by `apps/admin/src/compensation/decide.tsx` (Approve per row, Approve all).

A compensation plan can require up to 10 approvals (`approvals_required between 0 and 10`). The
state becomes `approved` when the number of standing `approved` decisions reaches that count.
Nothing checks that those decisions come from different people: `approvalDecision` refuses only
`decidedBy === requestedBy`, and the only unique index is on `(tenant, subject_kind, subject_id,
sequence)`.

**Failure scenario:** a plan requires 2 approvals. Approver A presses Approve on a salary change.
The change stays `pending` (1 of 2), so the new screen still shows Approve on that row and keeps it
in Approve all. A presses Approve again (or Approve all twice). Two approvals by A are counted and
the salary change becomes `approved` with no second person. The control the plan was configured for
is defeated, and the history shows two decisions by the same name.

This was already true of the API, but before #98 there was no button for it; the new screens make
it a two-click action.

**Fix:** in `decideCompensationHandler`, refuse when the subject's standing decisions
(`effectiveDecisions(existing)`) already include one by `currentActor()`
(for example `compensation.rejection.already_decided_by_you`). Back it in the database with a
partial unique index on `(tenant_id, subject_kind, subject_id, decided_by)` where
`reverses_decision_id is null and deleted_at is null`, or a trigger if reversed decisions must allow
the same person to decide again. Add a test: plan with 2 approvals, same approver twice, second
refused, state stays `pending`.

### M-1 Medium: a decision is accepted on a change that is no longer pending

**Where:** same handler. The admin code comment (`apps/admin/src/compensation/actions.ts`) says
"Compensation refuses ... a decision on a change that is no longer pending"; it does not.

`decideCompensationHandler` never looks at the subject's current approval state. A new decision is
appended and the state recomputed, and a single rejection makes any subject `rejected`.

**Failure scenario:** a raise was approved and took effect on 1 November, and November payroll was
paid on it. On 2 December a second approver posts `decision=rejected` for that subject (the form
hides the button, but the server action accepts any UUID). The record becomes `rejected`.
`compensation.reverse-decision` would have refused this (`reversal_after_effective_date`), so the
rule meant to protect consumed pay is bypassed, and payroll's next calculation reads a different
salary history than the one it paid on. Repeated `approved` posts on an approved subject also add
noise rows to the audit chain.

**Fix:** refuse unless `stateFromChain(existing, approvalsRequired) === 'pending'`
(`compensation.rejection.not_pending`, 409). Correct the admin comment.

### M-2 Medium: unbounded `currencyExponent` can freeze the admin server

**Where:** `apps/admin/src/payroll/actions.ts`, `minorOf()`:

```ts
const exponent = optionalNumber(form, 'currencyExponent') ?? 2;
...
BigInt(whole) * 10n ** BigInt(exponent) + ...
```

`currencyExponent` is a hidden field, so a caller can post any number. The calculation runs in
`measureOf` before `apiSend`, so the API's own `Max(4)` and the sign-in check (a missing
credential returns 401 inside `apiSend`) both come too late. Middleware lets every POST through
(`sessionDecision` passes non-GET requests).

**Measured on this container (Node 22):** `10n ** 100000000n` followed by `.toString()` held one
CPU for **23 seconds**. Larger exponents take longer until V8's BigInt size limit. The admin portal
is one shared Node process for every customer, so each such post blocks all requests to it.

**Who can do it:** anyone who has the server action id. Ids are the same for every tenant on one
build and appear in the HTML of the Payroll page for every `payroll.manage` holder of any customer;
once known, the post needs no session.

**Fix:** derive the exponent on the server from the currency code (`exponentOf(currencyCode)`,
already in `controls.tsx`) or reject anything that is not an integer from 0 to 4 before any
arithmetic; also cap `amount` to a sensible length (for example 18 digits before the point) before
`BigInt(whole)`. Add a unit test with `currencyExponent=100000000` that returns
`amountRequired` immediately.

### L-1 Low: one person may approve, finalize and reverse a run

`work-payroll-approver` holds `payroll.approve`, `payroll.finalize` and `payroll.reverse`, and no
rule requires the finalizer to differ from the approver. The calculator and approver are still two
people, so this is two-person control, not four-eyes on finalization. Acceptable for small
customers; worth a role split or an optional "finalizer must differ" setting for larger ones.
Owner decision, no change required for this PR.

### L-2 Low: approving a change to one's own pay

Compensation refuses only the person who recorded the change. A payroll approver who is also an
employee can approve a raise to their own job that a payroll admin recorded. Suggest refusing when
the approver's person holds the subject's employment (Work knows the caller's employment for
`read-own`).

### L-3 Low: long calculation in one request

`calculatePayroll` makes up to 20 sequential calls of 50 batches each inside one server action. If
the load balancer idle timeout (60 s by default on an ALB) ends the browser request first, the
person sees an error while the work continues, and pressing again starts a parallel resume. Payroll
refuses the losing run creation, so figures are safe; the risk is confusion and load. Consider
fewer calls per press (the page already says an incomplete run can be resumed).

### L-4 Low: deduction source not limited to the form's choices

The form offers `voluntary`, `loan_advance`, `benefit`, `payroll_adjustment`; the server action
passes any `deductionSource` and copies it to `payrollTreatmentCode`. The API also accepts
`statutory` and `unpaid_leave`, so a `payroll.manage` holder can create a group-wide deduction
treated as statutory. No permission is gained (the API allows it), but the portal should check the
same list it shows.

### L-5 Low: Approve all hides refusals after the first

`approveAllCompensation` reports only the first refusal. Rows refused because the approver recorded
them, or because a row changed meanwhile, are not listed. Suggest a count of approved and refused.

## For the author thread

Fix before merge: **H-1, M-1** (Compensation module, with tests) and **M-2** (admin portal).
Lows are optional and can be follow-ups. A short re-review of the fix commit is enough.
