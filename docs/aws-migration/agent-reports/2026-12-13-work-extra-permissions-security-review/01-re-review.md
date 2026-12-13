# Re-review: L-1 and L-2 fixes (munaxa-work#159 `3fb6c28`)

Date: 13 Dec 2026. Read-only; reviewer did not merge.

| Finding | Status | Evidence |
| --- | --- | --- |
| L-1 role-call budget / miscounting | **Fixed** | (b) `roleCallFor` takes a budget: `GET work-roles` and `GET members/:id/work-roles` spend `work-roles-read:<tenant>:<actor>` at 300/min; `PUT`/`DELETE`, logins and invitations keep `work-roles:` at 60/min. New controller spec: 3 page loads of 26 reads, then a `PUT` returns 200. (a) `typeOf()` returns `unknown` when a member's roles were not read; unknown people are out of the Outside count and filter, holders and the give list, and a status note says how many could not be read. |
| L-2 Roles tab only page 1 | **Fixed** | Roles tab links carry `page`, the tab has its own pager, and the panel says "Who has it on this page (n)" when there is more than one page. |
| I-4 give list offered the admin | **Fixed** | The signed-in membership is no longer offered. |
| L-3, L-4 | Open, owner calls | Unchanged by design. |

New Info I-6: Identity has its own limit of 120 organisation-role calls per person a minute (`ORGANISATION_RULES`), shared by reads and changes. With Work's read budget now 300, about four page loads in one minute can still reach Identity's limit, after which a give/take is refused with "too many" until the minute passes. The page now fails safe (unread people are shown as unknown and nothing is miscounted), so this is Info only.

Result after re-review: **0 Critical, 0 High, 0 Medium open; L-3 and L-4 open as owner calls; Info I-1 to I-3, I-5, I-6 open.**

Note: work#159 CI at `3fb6c28` showed the Mobile job failing at review time (not part of this change set); the builder owns that before merge.
