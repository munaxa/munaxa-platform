# Security review: Work "extra permissions" add-on roles and Users and roles page

Date: 13 Dec 2026. Reviewer: independent, read-only (did not merge or deploy the code under review).

Scope:
- munaxa-identity PR #78 at `ef509c7` (branch `claude/project-thread-hsufnz`): four add-on Work roles in `apps/api/scripts/work-roles.mjs` and `artifacts/work-roles.json`.
- munaxa-work PR #159 commit `a7432bc`: redesigned admin Settings > Users and roles (`apps/admin/src/app/access/page.tsx`, `apps/admin/src/access/board.tsx`, `api.ts`), which reads each listed member's roles and gives/takes roles through the existing `PUT`/`DELETE /identity/members/:membershipId/work-roles/:roleKey` routes.

## Result

**0 Critical, 0 High, 0 Medium, 4 Low, 5 Info.** The builder's claims hold. L-1 and L-2 (page behaviour) were sent to the builder; L-3 and L-4 are owner calls and need no code.

## What was checked and holds

| Claim | Evidence |
| --- | --- |
| No add-on role reaches an MFA-sensitive grant, so none belongs in `WORK_PRIVILEGED_ROLES` | Every grant of the 4 roles checked against `artifacts/work-mfa-sensitive-permissions.json` (Identity) and Work's `isMfaSensitive` rule (`apps/api/src/identity/mfa-sensitive-permissions.ts`): 0 hits. `check-catalogue-drift.mjs`: 299 grants, 89 sensitive, no drift. `work-roles.mjs --production` output is identical to the committed artifact. |
| Letters: issue without approve, no salary | `work:letter:include-salary` and `letter:approve` absent. `letters.issue` refuses a salary/payroll template without `include-salary`; `letters.read-issued` withholds the frozen values of such letters (`valuesWithheld`). A request on a template needing approval starts `pending_approval`, and only `approved` moves to `generating`; self-approval is refused in domain and DB. Letter variables come only from name, person number, employment number, start date, status. |
| People / employment read exposes no salary or private fields | `PersonView` returns date of birth, gender, marital status only with `people.person.read-sensitive` (not granted). `EmploymentView` carries number, dates, status, placement, manager; no pay. |
| Punch fixes: own day refused | `attendance.decide-correction` refuses the decider's own employment (and refuses when it cannot be read), refuses frozen days; self-approval also blocked by a DB check. Raw punch events with device evidence (`attendance.event.read`) and `attendance.export` are not granted. |
| Assets: hand over/take back only | Only `asset`/`category`/`custody` read plus `custody:assign`/`custody:return`; no asset manage/retire. |
| No self-grant or escalation | Unchanged routes require `identity.membership.manage` (MFA-sensitive). Identity refuses `self-assignment`, `segregation-of-duties` (pay prepare + decide), a privileged role on a stale sign-in (`reauthentication-required`), and inactive accounts; the membership is looked up in the caller's tenant before Identity is asked, so another company's member is "not found". The HR employee-login path can still give only `work-employee`. Salary viewer rule unchanged (`SALARY_VIEW` not in any add-on). |

## Findings

### L-1 Users and roles page can run out of its role-call budget and then shows wrong figures (Low)
Each load of `/access` makes 1 catalogue call + 25 member-role calls (`loadHeldRoles`, `Promise.all`) on Work's per-person limit of 60 role calls a minute (`work-role-calls.ts`). A third load, a filter click, or a give/take with its redirect inside one minute gets HTTP 429. Members whose roles were not read are dropped silently, and `AccessFigures`, `matches()` and `holdersOf()` then treat them as holding no role: employees appear under "Outside", admin and extra-permission counts and "Who has it" are too low, and the admin's next real give/take is refused. The table itself correctly shows a dash.
Fix sent: treat unread members as unknown everywhere (out of counts, filters, holders and the "give to" list, with a visible note), and give role reads their own budget so reads cannot starve changes.

### L-2 Roles tab sees only the first 25 people (Low)
"Who has it" and "Take away" on the Roles tab are built from page 1 only (its links drop `page`). An admin revoking an extra permission from everyone cannot see holders beyond the first 25. A small note says only the first page is shown.
Fix sent: carry the page on Roles tab links with a pager, and word counts as "on this page".

### L-3 Punch-fix approvals change pay on a password alone (Low, owner call)
`work-extra-punch-fixes` holds `attendance.correct.approve`, which is not MFA-sensitive. Before this PR only `work-hr-admin` and `work-hr-officer` held it, and both require two-step sign-in. Approved fixes change worked minutes and so payroll deductions/overtime. Bounded: only requested fixes, own day and frozen days refused, employees' requests capped to recent days and a monthly limit. Accept, or add the role to `WORK_PRIVILEGED_ROLES` (holders must then use two-step).

### L-4 Company-wide announcements on a password alone (Low, owner call)
`work-extra-announcements` holds `announcements.announcement.manage`, which sends push notifications to all employees. Before, only `work-org-admin` and `work-hr-admin` (both two-step) held it. A stolen password could send a convincing message to all staff. Same choice as L-3.

### Info
- I-1 All 4 add-on roles read the tenant-wide people and employment register (names, numbers, units, managers). Needed for the pickers; no private fields.
- I-2 `work-extra-punch-fixes` reads attendance days for the whole company, not only one team. Matches the HR-style task the owner described.
- I-3 `work-extra-letters` can issue a non-approval letter for any employee, including one they requested themselves; such letters carry only name, numbers and dates.
- I-4 The Roles tab "Give it to" list includes the signed-in admin; Identity refuses with `self-assignment`. Hiding them avoids a confusing error (sent as optional).
- I-5 The add-on roles exist in an organisation only after the next Work roles reseed.

## Re-check
Pending the builder's L-1/L-2 commit; a re-review will be added as `01-re-review.md`.
