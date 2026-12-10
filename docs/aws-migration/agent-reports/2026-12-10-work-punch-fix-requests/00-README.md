# Work: employees ask HR to fix missed punches, and no offline punching (10 Dec 2026)

Thread "Let employees ask HR to fix missed punches". Code: munaxa-work#151 and munaxa-identity#76.
Security review: [2026-12-10-work-punch-request-security-review](../2026-12-10-work-punch-request-security-review/).
Not deployed.

## Owner decisions

- 10 Dec 12:44 UTC, "Yes": an employee who gets a missed-punch alert can send HR a fix request
  with the real in or out time and a short reason. HR approves or rejects it in the admin.
  Nothing changes until HR approves. This reverses the 9 Dec decision "only HR corrects" for
  requests only. HR still corrects directly as before.
- 10 Dec 12:45 UTC: "i dont want the employee to can punch while he is offline or cant connect
  to server or out of geofence". Offline punching is removed entirely.

Limits chosen (constants in `own-request-views.ts`, not a tenant setting yet): today and the
last 7 days; at most 5 requests a month (withdrawn ones count); one open request per day and
punch kind.

## What was built

### Employee (Work app and /me website)

- Missed punches screen in the app: "Ask HR to fix" on each missed punch, "Ask HR to add a
  punch" for any of the allowed days, requests left this month, and "My requests to HR" with
  state, HR's note and Withdraw while it waits.
- /me website: the Requests page under Attendance has the same form and list.
- API: `POST /me/attendance/corrections` {attendanceDate, punchKind, occurredAt, reason} and
  `POST /me/attendance/corrections/:id/withdrawal`. `GET /me/attendance` returns
  `ownRequests` and `requestAllowance`.
- Permission `attendance.correct.request-own` (Identity grant
  `work:attendance:correct:request-own`), given to the employee role.

The request is stored as a correction in state `requested` (kind `add_event`, reason code
`employee_request`). The server refuses: a future time, a day older than 7 days or in the
future, a day outside the job, a locked (frozen) day, a time outside the day, a second open
request for the same day and punch, and more than 5 in a month. Messages in English and Arabic.

### HR (admin website)

- The attendance day page shows "Requests from the employee" with the time, reason, an optional
  note, and Approve or Reject (people holding `attendance.correct.approve`).
- The HR officer role now holds `work:attendance:correct:approve` (identity#76).
- Approving writes a new punch event (punches are never edited, ADR-0052) and works the day out
  again; the missed-punch alert clears. The request keeps who asked and who decided.
- Nobody decides a request for their own day: the domain refuses `requestedBy == decidedBy`,
  and the decision also refuses when the day belongs to the decider's own job. If the decider's
  own job cannot be read from Identity, the decision is refused (`own_employment_unknown`).
  The same applies to direct HR corrections.
- `CorrectionDecision` and `WaitingRequests` components are exported for the admin redesign's
  Corrections table.

### No offline punching

- App: the saved-punch queue is gone (`PunchQueue` replaced by `PunchSender`); old saved
  punches are discarded at start. No connection, server error or outside the clock-in area
  means the punch is refused with a clear message, and nothing is saved for later.
- Server: an own punch marked `capturedOffline` is refused (`offline_punch_not_accepted`),
  and `reportedAt` is ignored: the server's time is the punch time. This keeps the work#145
  H-1 hole (backdated own offline punches) closed for good.
- The geofence check is unchanged: outside the area is refused.

## Security review result

0 Critical, 0 High, 0 Medium, 2 Low, 3 Info.

- L-2 (own-day check went ahead when Identity could not be read): FIXED in 986edca.
  Covering only the primary job (not a second job) stays a residual.
- L-1 (limits are check-then-insert, so parallel requests can pass them): ACCEPTED residual.
  Worst case is a few extra requests, all still waiting for HR; nothing changes without HR.
- Info: I-1 the request read looks at the latest 200 corrections; I-2 mock location on the
  phone can still fool the geofence (unchanged); I-3 the /me form falls back to UTC if the
  zone is missing.

## Checks

Local: attendance 146 tests, API identity and attendance 442, admin attendance 78, portal 34,
Flutter analyze clean and 111 tests, standards, architecture, dependencies, localization,
prettier, OpenAPI current. CI on both PRs.

## To deploy (when Tamer asks)

API, admin and portal images; new APK; Work roles reseed and Identity restart (new grants).
No migration.
