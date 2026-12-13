# Addendum B: app stand-in note and approval step time limits (munaxa-work#160 at `f37660c`)

Date: 13 Dec 2026. Read-only; nothing merged or deployed by the reviewer.

## App stand-in note (`e795a54`)

The phone app shows "You are approving for X until <day>" on Home and "Stand-in (standing in for Manager)" on the employee's own waiting leave or claim step. It only reads the employee's own `/me/leave/profile` (reviewed in [01](01-re-review.md)); no new API, no other person's data. Decided steps keep the real manager's name. **No findings.**

## Step time limits (`f37660c`)

- New table `leave_step_time_limit`: tenant row policy (`app_protect_table`), one live row per flow (partial unique index), kind limited to leave type or claim type, hours 1 to 8,760 checked in the database as well as the API.
- `GET /leave/step-time-limits` (`leave.read`): company settings only (flow id and hours), no personal data, max 1,000 rows.
- `PUT /leave/step-time-limits/{leave_type|claim_type}/{id}` (`leave.policy.manage`, the people who already set up leave and claim types): id must be a UUID and must be a leave type or claim type of this company, otherwise 404; removing a limit keeps the row as a soft-deleted record of who set it.
- The limit is a target only: nothing moves a request, changes an approver or writes anything when it passes. "Past time limit" in Approvals is worked out in the admin site from requests the reader can already see.

Result: **no new findings.** Info I-5: two people saving a first limit for the same flow at the same moment get one error from the unique index instead of a clean "try again"; the data stays correct.

## Final totals for munaxa-work#160

Later commits `49fea53` (formatting) and `6c73c1c` (step time-limit store types moved to their own file to break an import cycle) were checked: no logic change.

0 Critical, 0 High, 1 Medium (fixed), 1 Low (fixed), 5 Info. **0 open Critical/High/Medium/Low.** The reviewer did not merge work#160.
