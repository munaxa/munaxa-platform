# Work: the remaining fixes after the 13 Dec owner test

**Date:** 13 Dec 2026
**Owner ask:** at 16:22-16:29 UTC Tamer asked why some items were not built and said "Can we fix all the remaining?", then "Proceed". At 16:26 UTC he decided that two-step sign-in is **not** required for the extra-permission roles ("the hr manager can do these, if he want to enable it he can later").
**Result:** everything remaining is built in munaxa-work#160 (merge `44f6514`). **Nothing is deployed.**

## What was built

| Item | What was done |
| --- | --- |
| Pending or refused salary changes were paid (pre-existing H-1 from the [bonus and reports review](../2026-12-13-work-bonus-reports-security-review/)) | Payroll now pays only recurring pay that is approved or needs no approval. While a change waits, or after it is refused, the person keeps the pay approved before it, for the change's dates. A first salary that still waits pays nothing. A time-limited item (for example a temporary allowance) is never paid past its approved end because of such a change, and changing its amount keeps its end date. |
| Home "Without a login" and "Without payroll profile" | Two new counts in the People panel. They come from two new reads that answer only which of up to 200 given jobs have a login or a payroll profile, ids only. Home asks for up to 1,000 people and shows nothing when a read fails. |
| Home "Pay date" and "Pay changes this month" | The Payroll panel shows this month's pay date (from the open pay period) and how many approved pay changes start this calendar month, counted across the whole company. |
| App: stand-in note | A person standing in for an approver sees "You are approving for X until <day>" on Home; tapping it opens My team. Home reads it again on each refresh. |
| App: "X (standing in for Y)" | An employee whose manager is covered sees the stand-in on the manager step of their waiting leave and claims. Decided steps keep the manager's name. |
| Approval workflows: step time limits | Each leave flow and claim flow can have a time limit for each step (hours or days), set in Settings > Approval workflows by whoever sets up leave and claim types. It is a target only: nothing moves when it passes. Approvals "Past time limit" now also counts leave and claims where step n has waited longer than n times the limit since the request. |
| Two-step sign-in for the extra-permission roles | **Not built, owner decision (16:26 UTC).** L-3 and L-4 of the [extra-permissions review](../2026-12-13-work-extra-permissions-security-review/) are owner-accepted risks; a company can still turn on two-step for its people. |

## New server parts

- Compensation: payroll period read pays only approved recurring pay; a change records the end the period it replaced had (`superseded-ended-on`, written by the server only); dashboard `approvedChangesThisMonth`.
- Identity: `GET /identity/employments-with-login?employmentIds=` (`identity.membership.read`) and an internal query `identity.approval-cover-for-job` (`identity.delegation.read`, no route).
- Payroll: `GET /payroll/statutory-profiles/{country}/coverage?employmentIds=` (`payroll.read-result`).
- Leave: my-profile adds `standingInFor` and `managerStandIn`; `GET /leave/step-time-limits` (`leave.read`) and `PUT /leave/step-time-limits/{leave_type|claim_type}/{id}` (`leave.policy.manage`).
- **New migration `20261213170000_leave_step_time_limits`** (table `leave_step_time_limit`).

## Security review

Independent review: [2026-12-13-work-remaining-fixes-security-review](../2026-12-13-work-remaining-fixes-security-review/) (platform#441). 0 Critical, 0 High, 1 Medium and 1 Low, both fixed, 5 Info, **0 open**.

## Checks

- Unit tests: compensation 103, leave 148, identity (approval cover 10), payroll statutory profile 8, admin 1,215, API 906, Flutter app 125. Postgres tests run in CI.
- Repo checks (standards, architecture, localization, dependencies), OpenAPI document and Prisma schema current.
- CI green on the merged head.

## Next Testing start

New APK (built from main automatically), **two migrations** (`20261213120000_assets_mobile_number` from #159 and `20261213170000_leave_step_time_limits`), roles reseed and Identity restart (from #159 / identity#78).
