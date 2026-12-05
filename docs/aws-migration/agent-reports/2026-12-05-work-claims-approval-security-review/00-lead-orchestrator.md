# Independent security review: Work claims open like leave, managers answer them on My team (munaxa-work#116)

- **Date:** 5 Dec 2026
- **Asked by:** project coordinator, after the owner's request (5 Dec, 18:38 UTC): "Reimbursement and overtime should have also workflow approval that can be set like leaves, and in the app should be like leaves when press on it".
- **Reviewed:** munaxa-work#116 at `703c41e` (branch `claude/project-thread-swgd9f`), 16 files, +614/-120. Read-only review; earlier claims review: platform#320 (munaxa-work#105).
- **Nothing deployed, no AWS change.** Labels: [V] verified in code, [R] recommended.

## Result

**0 Critical, 0 High, 0 Medium, 0 Low, 3 Info. Clear to merge.**

## Scope check [V]

The author said there is no server, permission, route or database change. Confirmed: the diff touches only `apps/mobile/` (Flutter app and its tests), `apps/admin/src/leave/claims.tsx` plus its test and locale strings, and one ADR paragraph (ADR-0087). Nothing under `packages/`, `prisma/`, `apps/api/` or the portals changed. The app now calls two endpoints that already existed since munaxa-work#105:

- `GET /api/v1/my-team/leave/claims?state=pending_approval` (query `leave.team-claims`, permission `leave.readTeam`)
- `POST /api/v1/my-team/leave/claims/:claimId/decision` (command `leave.decide-team-claim`, permission `leave.approveTeam`)

## What holds [V]

| Area | Finding |
| --- | --- |
| Manager sees only direct reports | `leave.team-claims` lists only `teamOf()` (the caller's own direct reports, from Employment). An empty team becomes an empty id list, which matches nothing (not "everyone"). The app's `canSeeTeam` gate is cosmetic; the server enforces the permission and the reach. |
| Decision only on the manager's step | `leave.decide-team-claim` returns 404 for a claim outside the team, and `decide()` refuses with `not_your_approval_step` unless the step now waiting is `line_manager`. The app filters to `awaiting == line_manager` too, but the server is the guard. |
| No self-approval | `decide()` refuses when the decider raised the claim or holds the claim's employment (`self_approval_not_permitted`), and refuses a second decision by the same person (`already_decided_by_this_approver`). Optimistic version check (`expectedVersion`) stops a double tap from deciding twice. |
| Tenant isolation | `claim.repository.list` filters `tenant_id = $1` from the transaction's tenant, plus RLS; all values are bound parameters. The new app code passes no tenant or employment id of its own. |
| Approver notes to the employee | The employee's sheet reads `GET /me/leave/claims` (own employment only). Notes come from `decisions[].comment`, which that endpoint already returned; the sheet shows the latest non-empty one, as a leave request does. Flutter `Text` renders it as plain text. |
| Notes and amounts to the manager | The manager's claim sheet shows type, date, hours or amount, project, the employee's note and whether a document is attached, all from the existing team endpoint. The manager web portal already showed the same note and amount since #105. The sheet does not show the manager's own manager (`managerName` only when `own`), and has no take-back button (`own: false`). |
| Take back | Only on the employee's own sheet, only while waiting, then the existing confirmation dialog and `/me/leave/claims/:id/withdraw`, which the server limits to the caller's own claim. |
| Admin HR screen | `stepProgress()` builds text from step names, decision values and dates; React escapes it. No new data is fetched; the HR register already returned `decisions`. |

## Info

| Id | Finding | Status |
| --- | --- | --- |
| I-1 | **Earlier approvers' notes reach the manager.** The team endpoint returns every decision with its comment. If HR orders a claim type as HR first, then direct manager, the manager now reads HR's note in the app (the web portal already received it in the response). With the default order (manager first) there is nothing earlier to see. Leave requests strip more for managers (`forTeam` allow-list) because sick-leave words are close to health data; claims carry no health data. | [R] Accept. If HR notes should stay with HR, add an allow-list for team claim views like leave's `forTeam`. |
| I-2 | **Lists stop at 200 claims.** Home count and My team ask the existing endpoint, which returns at most the 200 newest claims (L-3 in platform#320). A manager with more than 200 claims waiting would see a lower count. Not a security issue. | Accept (unchanged). |
| I-3 | **`state` query is not checked against the list of states.** An unknown value matches nothing (bound parameter, text compare), so it is harmless. Pre-existing. | [R] Optional: validate in the controller like other filters. |

Open Lows from platform#320 (L-1 double claims, L-2 HR officer approves through `leave.approve`, L-4 a claim can get stuck when one person holds both steps, L-5 any 3 letters as currency) are unchanged by this PR.

## Checks

- CI on `703c41e` at review time: Product isolation and Standards passed; Lint · Typecheck · Test · Build failed only at `prettier --check` on `apps/admin/src/leave/claims.test.tsx` (formatting, not a security issue; sent to the author to fix); Mobile and Images were still running.
- Mobile widget tests in the PR cover: tapping an own waiting claim shows its approvers and can take it back; a declined claim opens with the manager's note and no take-back; a manager answers a direct report's claim on My team and can open it. The admin test covers `stepProgress`. The Home count has no test of its own.
