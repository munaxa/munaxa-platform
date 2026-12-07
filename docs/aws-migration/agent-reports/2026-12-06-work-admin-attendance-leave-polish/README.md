# Work admin: names instead of IDs, easier clock-in rules, no sign-out while working, leave editing, approver stand-ins (6 Dec 2026)

Thread: "Polish Work admin attendance screens". Owner (Tamer) tested the Work admin on Testing on 6 Dec and asked for the items below. Two choices were made by the owner on decision cards.

## Owner asks and decisions

| # | Ask (owner's words, shortened) | Outcome |
|---|---|---|
| 1 | "In the site make button in attendance with work color" | Clock-in areas buttons (Change, Remove, Use any site, back link) in Work maroon. work#121 |
| 2 | "In days the employment is uid fix that" | Attendance Days, roster, corrections and "fix these" show the employee name with the employee number beneath. work#121 |
| 3 | "In clock in areas make adding people to rule easier like multi select or search or sort by number or alphabet" | People picker: search, sort by number or name, select all shown, clear, count; one rule for many people at once (max 500). work#121 |
| 4 | "In leaves the employment and the approver and the leave type is uid" (+ sweep) | Leave register, request, approvals, movements, balances, reconciliation, accrual runs show names. Who acted (`user:<id>`) is named through a new Identity read `GET /identity/user-jobs`. work#121 |
| 5 | "Leave type and policies should be editable by admin or hr manager" | **Owner card: only the organisation admin and the HR manager.** Change name and document rule of a type; change a rule's limits (per request, per year, in a row, notice, backdating, document). Applies to new requests only; unit, code, pay, accrual and carry-over stay fixed. HR officer loses `leave.policy.manage/publish`. work#123 + identity#70 |
| 6 | "Add also delegation for the approver if he is not available" | **Owner card: only HR or the admin set a stand-in (approvers cannot set their own).** HR names approver, stand-in, first and last day, reason; the stand-in decides the manager's step for leave and claims on My team (app and portal), never their own request. Settings > Approver stand-ins. work#123 + identity#70 |
| 7 | "Fix the time out for the site, it sign me out while working" | Cause: 15-minute access cookie and 15-minute Identity idle window, refreshed only on navigation after expiry. Fix: the admin renews the session every 8 minutes while the person is active (one tab at a time), and refreshes 2 minutes before expiry on navigation. Identity's 12 h absolute limit is unchanged. work#121 |

## Pull requests

- munaxa/munaxa-work#121 — asks 1-4 and 7. Security review [2026-12-06-work-admin-names-keep-alive-security-review](../2026-12-06-work-admin-names-keep-alive-security-review/) (platform#368): 0 Critical, 0 High, 0 Medium; all 4 Lows fixed before merge. **Merged** (squash `8eb399a`).
- munaxa/munaxa-work#123 — asks 5 and 6. Security review [2026-12-06-work-leave-editing-stand-ins-security-review](../2026-12-06-work-leave-editing-stand-ins-security-review/): 0 Critical, 0 High, 0 Medium, 5 Low, 6 Info; all 5 Lows fixed in `f23fd85` (company time zone for stand-in days, main job only, wording for waiting requests, before/after audit events, leave documents stay with the direct manager). **Merged** (squash `844582e`).
- munaxa/munaxa-identity#70 — roles for asks 5 and 6 (no finding). **Merged** (squash `707d6e5`).

## Security design notes (asks 5 and 6)

- The org admin edits leave without `leave.read`: new `GET /leave/setup/types|policies` behind `leave.policy.manage` return only definitions, never anybody's leave.
- Stand-ins use a new, narrow permission `identity.approval-cover.manage` (MFA-sensitive). The HR manager gets only this, **not** `identity.delegation.manage`, which could create cover of any scope and so make anybody act for a payroll or Workflow approver. The command only creates scope `work.approvals`; withdraw refuses any other scope.
- The team widening is read for the caller only, at the current instant, under a service grant of `identity.delegation.read`; any failure answers "nobody". The caller's own employment is always removed. Deciding still needs `leave.approve-team` (Manager role).

## Not done / follow-ups

- No push notification to the stand-in yet (new requests still notify the absent manager).
- Stand-ins decide a covered team's leave and claims but do not open the covered team's leave documents (direct manager only, review L-5).
- Existing organisations get the role changes only when `seed-work-roles` is run for them **and Identity is restarted** (role definitions are cached in process).
- Nothing deployed: Testing is off (owner finished testing for the day).
