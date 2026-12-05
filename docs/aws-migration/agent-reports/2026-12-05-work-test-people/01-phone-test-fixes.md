# Addendum: fixes from the owner's phone test (5 Dec 2026)

Tamer tested the Work app on two phones as Yazan (manager) and Reem (employee) at about 17:34 to 17:44 UTC.

## What he found and what changed (munaxa-work#112, merged 94a8744)

| Finding | Fix |
|---|---|
| Yazan's home tile said 3 approvals waiting while the list showed 2, and stayed at 3 after he approved | The tile now counts only requests waiting on the manager's own step, the same rule as the Team list |
| Reem's leave still said "Waiting for Yazan" after he approved | Own leave reads now return `awaiting`; the row says "Waiting for HR" or "Waiting for the company doctor" |
| Leave shown in hours | All leave in the app is shown in days (8 hours = 1 day, to one decimal). Overtime claims stay in hours |
| Reem wants to see each approver and their status, with cancel below | Tapping any leave opens a sheet: approvers in order (Direct manager with name, HR, Company doctor), each Approved/Declined on date, Waiting for a decision, Not yet, or Not needed; the approver's note; "Cancel this request" while it can be cancelled |

API change: `GET /me/leave/requests` adds `awaiting` and `stepDecisions` (`step`, `decision`, `decidedAt`) for requests with named steps. It does not expose who decided, or step comments other than the decision in force.

Push notifications were requested too and are built in a separate thread (munaxa-work#113, not part of this change).

## Delivery

- CI green on 0b87690; squash merged as 94a8744.
- Testing APK: https://github.com/munaxa/munaxa-work/releases/tag/work-mobile-testing-1.0.10 (about 90 MB, a universal APK with all three Android CPU builds, same as 1.0.9).
- Images published, Testing deploy dispatched (run 47553631461): Work 5776467 -> 94a8744, Work migrations ran, services rolled, green at about 18:31 UTC.

## Not verified

- No live tap-through on a phone by the agent; app widget tests and leave module tests cover the sheet, step lines and cancel.
