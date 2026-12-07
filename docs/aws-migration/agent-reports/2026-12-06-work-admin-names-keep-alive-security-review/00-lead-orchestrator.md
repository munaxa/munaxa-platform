# Security review: Work admin names, user-jobs read, keep-alive, multi-person clock-in rules

- Date: 6 Dec 2026
- Reviewed: [munaxa-work#121](https://github.com/munaxa/munaxa-work/pull/121) at `2d26f0e` (branch `claude/project-thread-1jgoi1`)
- Reviewer: independent Claude thread "Review Work admin names and keep-alive security". Code reading only; nothing deployed, no AWS call.
- Verdict: **0 Critical, 0 High, 0 Medium, 4 Low, 4 Info. Clear to merge** once the author has decided on the Lows (none blocks).

Labels: [V] verified in code, [U] unverified, [R] recommended.

## 1. New read `GET /identity/user-jobs` (`identity.jobs-for-users`)

What it does: for up to 100 workforce user ids, returns each person's membership in the tenant in context and its primary job link.

- **Tenant isolation [V].** `memberships.byUser` filters `workforce_user_id = $1 and tenant_id = $2` with `$2 = transaction.tenantId`; `employmentLinks.primaryFor` filters `tenant_id = $1 and membership_id = $2 and status = 'linked'`. A user with no membership in the tenant in context is left out, so nothing about other tenants is disclosed. Database RLS on these tables is an extra layer.
- **Permission [V].** Guarded by the existing `identity.employment-link.read`. In `munaxa-identity/artifacts/work-roles.json` only `work-org-admin`, `work-hr-admin` and `work-hr-officer` hold it, and all three already hold `identity.membership.read` (the member register). The new read tells them nothing they could not already list.
- **Enumeration [V].** Ids are UUIDv7 and only answer for members of the caller's own tenant, which those roles can already list. No new enumeration surface. Batch capped at 100 by the DTO regex and again by `slice(0, 100)` in the handler; duplicates removed.
- **Admin use [V].** `shell/actors.ts` only names an actor if the employment is in the page's own employment list, which was read as the signed-in user, so a reader who may not see a person still sees only the number or id.

## 2. Browser keep-alive (`SessionKeepAlive`)

- **Absolute limit [V].** Identity enforces the 12 h absolute deadline on every refresh (`auth.service.ts` re-checks the session at each rotation; `absoluteExpiresAt` is never extended). The keep-alive cannot make a session live longer than 12 h.
- **Idle limit.** Server idle is 15 min, renewed by each refresh. The keep-alive only renews while there was a key, click, touch, scroll or input in the last 10 min. See L-1 for the resulting real idle window.
- **CSRF [V].** `POST /api/auth/refresh`, same origin, `content-type: application/json`. The refresh cookie `__Secure-mx_refresh` is `HttpOnly`, `Secure`, `SameSite=Strict` and path-scoped to `/api/auth/refresh`, so a cross-site page cannot make the browser send it, and a cross-origin JSON post needs a preflight. The keep-alive sends `{}` (no organisation switch), the same body the existing refresh page sends.
- **Token handling [V].** The keep-alive never reads a token; the browser carries the cookies and Identity rotates the refresh token (reuse detection on).

## 3. Multi-person clock-in rule (`setSiteRule`)

- **[V]** Each person is the same per-person `PUT /attendance/work-sites/people/:employmentId` as before, sent as the signed-in user, so Attendance checks permission and tenant for every person. The API takes `ParseUUIDPipe` on the id; the admin URL-encodes it. Capped at 500, duplicates removed, stops at the first refusal.

## Findings

| ID | Severity | Finding | Fix |
| --- | --- | --- | --- |
| L-1 | Low | Real idle window is up to about 25 min, not 15. The timer still renews if the last activity was up to 10 min ago (`ACTIVE_MS`), and Identity then allows 15 more min. | [R] Lower `ACTIVE_MS` to 2-3 min (activity itself already triggers a renewal when one is due), so an untouched screen signs out about 15-18 min after the last touch. Or accept as the owner's "don't sign me out while working" trade-off. |
| L-2 | Low | Every open admin tab runs its own keep-alive. Two tabs (or a keep-alive and the refresh page in another tab) refreshing at the same moment send the same refresh token twice; Identity's reuse detection then revokes the whole session (sign-out) and records a false `token-reuse` security event. | [R] Wrap the refresh in `navigator.locks.request('munaxa-work-refresh', ...)` and keep the last renewal time in `localStorage`, so only one tab renews and the others see it was done. |
| L-3 | Low | After a refused refresh (401, session ended or revoked) the keep-alive keeps posting every 30 s while the person is active, because `lastRenewed` is not updated. Noise against the auth rate limiter and logs. | [R] Stop the keep-alive after a 401/403 (the next navigation goes through the refresh page as before). |
| L-4 | Low | `UserJobsQuery` regex `[0-9a-fA-F-]{36}` accepts non-UUID strings such as 36 dashes. `workforce_user_id` is a `uuid` column, so Postgres likely fails the cast and the caller gets a 500 instead of a 400 [U]. Only reachable by the three admin roles. | [R] Use a strict pattern (`[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}`, case-insensitive) or validate each id with `isUUID`. |
| I-1 | Info | The user-jobs test has no cross-tenant case. | [R] Add a test with a member of tenant B asked from tenant A (expect left out). |
| I-2 | Info | `byUser` also answers for suspended or removed (not deleted) members, so former staff who acted are still named. Intended. | None. |
| I-3 | Info | A rule save for many people is up to 500 sequential API calls in one server action; a refusal part way leaves earlier people changed (the screen says so). | None; consider a bulk command later. |
| I-4 | Info | `encodeURIComponent` leaves `.` and `..` as is, so a crafted form value `..` would normalise the path. Pre-existing (the old `segment()` did the same) and still authorised per call; no PUT route is reachable that way. | Optional: reject ids that are not UUIDs in the server action. |

## Hand-off

Findings posted on munaxa-work#121 and sent to the author thread "Polish Work admin attendance screens". The reviewer did not merge #121.
