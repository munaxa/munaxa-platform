# Re-review: Work leave steps and the company doctor (munaxa-work#103 head `0113f78`)

**Date** 2 Dec 2026 · read-only, nothing deployed. [PR review](https://github.com/munaxa/munaxa-work/pull/103). Tests not run here [U]; CI was in progress at review time.

## Result: 0 Critical, 0 High, 0 Medium remain

| Finding | Status |
| --- | --- |
| M-1 own leave approved at HR or doctor step when raised by someone else | **Fixed [V by reading].** The decision rule refuses when the request's employment is the caller's own primary employment; both queues leave out the caller's own leave. |
| M-2 existing rules had no steps while the HR officer approves | **Fixed.** A rule with neither steps nor a count gets direct manager then HR officer; migration `20261202162000_leave_default_approval_route` gives that route to every draft or published rule needing approval with no steps, meets the check constraint and restores FORCE RLS in the same block. |
| L-1 queue read only the newest 200 | Fixed: pages through pending requests (bound 5,000). |
| L-2 doctor step on any type, L-3 health text | Fixed: setup hint "use Company doctor only on medical leave", doctor comment hint "do not write a diagnosis". |
| Nit: doctor door said which step waits | Fixed: 404 once the doctor's turn has passed. |
| L-4 stuck request, L-5 rejected amendment | Open, follow-up in the building thread. |

## Residual Lows (no action needed before merge)

- **R-1** The own-leave check uses the caller's primary employment; a second employment of the same person is not covered.
- **R-2** Requests raised before the change keep no steps, so one HR officer can still approve those alone until they are decided.
- **R-3** The migration sets any rule that asked for three or more approvals to two steps; HR should check such rules on Leave setup.

Verdict: clear to merge work#103 once CI passes, then identity#66.
