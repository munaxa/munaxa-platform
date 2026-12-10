# Security review: employee punch-fix requests and no offline punching (munaxa-work#151, munaxa-identity#76)

- Date: 10 December 2026
- Pull requests: https://github.com/munaxa/munaxa-work/pull/151 at `c2fe1c3`, https://github.com/munaxa/munaxa-identity/pull/76 at `193276d` (branch `claude/project-thread-eohh3c` in both)
- Owner decisions behind the change: Tamer, 10 Dec 12:44 UTC "Yes" (employees ask HR to fix a missed punch, HR decides) and 12:45 UTC (no punching while offline, without a server connection or outside the geofence)
- Read-only review. The reviewer did not merge or push code. The building thread "Let employees ask HR to fix missed punches" fixes and merges.
- PR reviews: [work#151](https://github.com/munaxa/munaxa-work/pull/151#pullrequestreview-6280492679), [identity#76](https://github.com/munaxa/munaxa-identity/pull/76#pullrequestreview-6280492887)

## Result

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low | 2 |
| Info | 3 |

**0 Critical, High or Medium. Nothing from this review blocks merge** once CI is green.

## Key questions

| Question | Answer |
|---|---|
| Can an employee get a punch applied without HR? | **No.** `attendance.request-own-correction` only writes a `requested` correction (no event, no day change). Only `attendance.decide-correction` (`correct.approve`) or `attendance.correct-directly` apply one, and the employee role holds neither. |
| Can anyone request for someone else? | **No.** The body has no employment field (extra fields are rejected by the global `ValidationPipe`), the employment comes from the session and fails closed, and the requester is the signed-in person. |
| Can HR approve their own request? | **No.** The domain refuses the requester deciding (`correction_self_approval`); the new `correction_own_day` check refuses deciding one's own day whoever asked (edge cases in L-2). |
| IDOR on withdrawal? | **No.** The row must be in the tenant, on the caller's own employment, and asked by the same person as an employee request; otherwise "not found". The domain also checks the withdrawer is the requester. |
| 9 Dec H-1 (own offline punch backdating) still closed? | **Yes, more strongly than before.** `capturedOffline: true` is refused first, and `reportedAt` is no longer passed on, so ingestion uses the server's time. The app's offline queue is removed and old queued punches are thrown away unsent. M-1 (own manual/import refused) is unchanged. |

## Findings

### L-1 (Low, ACCEPTED by the builder) Request limits are checked, not enforced by the database
"One open request per day and punch" and "5 a month" are read and then inserted with no lock or unique index, so two parallel requests can both pass. HR still decides each one. Fix option: a partial unique index on open employee requests, or a row lock on the employment. Follow-up is fine.

### L-2 (Low, FIXED in `986edca` for the outage case) The own-day check on a decision fails open and covers the primary job only
The decider's own employment comes from Identity's primary-employment lookup, and any error answers "none". During an Identity error, or for a second (non-primary) job, an HR officer could decide a request a colleague filed on the officer's day. This needs two HR people acting together or an outage; self-approval stays refused. Fix option: refuse the decision when the lookup fails.

### I-1 (Info) 200-row window for the limit count
The limit and allowance read the newest 200 corrections of the employment. Only HR making over 200 corrections on one person could hide older employee requests from the count.

### I-2 (Info) Geofence trusts the phone's reported location
A phone with a mock-location app can pass the area check. Same residual as the geofence review of work#101. The server-time change removes the time part of the risk.

### I-3 (Info) Employee website falls back to UTC
If reading `/me/attendance` fails, the website reads the typed time as UTC. The server's "time belongs to the day" check bounds this, and HR sees the time before approving.

## Follow-up (10 Dec, 13:20 UTC)

- **L-2 fixed in work#151 `986edca`**, checked by the reviewer. The audience now has `ownEmploymentChecked()`, which answers `null` when Identity cannot be read. An HR decision and a direct correction then refuse with `own_employment_unknown` (fail closed), and a test covers it. The API wiring (`attendance.composition.ts`) uses the class that implements it. Covering only the primary job stays as an accepted residual.
- **L-1 accepted** by the building thread as a residual: the worst case is a few extra requests, all still waiting for HR.
- identity#76 `bcfaa46` only updates an integration test for the HR officer's new approve grant. work#151 also merged main (`09df48d`, locale conflicts only).
- Open after follow-up: 0 Critical, 0 High, 0 Medium; L-1 and the primary-job part of L-2 accepted.

## Roles (identity#76)

- `work-employee` gains only `work:attendance:correct:request-own`.
- `work-hr-officer` gains `work:attendance:correct:approve`; it already held `correct:direct` and `correct:request`, so HR's power over punches does not grow.
- Deploy needs the roles reseed and an Identity restart (no migration).

## What was reviewed

`own-correction.use-case.ts`, `own-request-views.ts`, `own-missed-punches.ts`, `correction.use-case.ts` (decide), `domain/correction.ts`, `self-service.use-case.ts`, `ingest.use-case.ts`, `punch-place.ts`, `my-attendance.controller.ts` and DTOs, `attendance-audience.ts`, `correction.repository.ts`, the admin decision action, the employee website actions, the mobile `PunchSender`, and the tests `own-correction.test.ts` and `review-fixes.test.ts`. Identity: `work-roles.mjs`, `artifacts/work-roles.json`, `artifacts/work-permissions.json`. Tests were read, not run.
