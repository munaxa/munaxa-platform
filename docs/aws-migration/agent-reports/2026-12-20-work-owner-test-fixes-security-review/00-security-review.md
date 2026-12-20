# Security review: Work owner test fixes 20 Dec (munaxa-work#188)

- Date: 20 Dec 2026
- Reviewed: munaxa-work PR #188, branch `claude/project-thread-xu3ltn`, head `53e59b6` (165 files, 14 commits, owner test fixes of 20 Dec). No migrations.
- Type: independent, read-only code review. The reviewer does not push code and does not merge #188.
- Result: **0 Critical, 0 High, 1 Medium, 3 Low, 7 Info.** Findings sent to the builder thread ("Collect and fix issues from today's test") to fix on the same PR.

## In plain words

Nothing lets a person see or change data they should not. One real bug to fix before merging:
if someone sends a rota change with a wrong day number, the system can save half of the change
(a stray copy of the rota) instead of refusing it cleanly. Three small hardening points: the new
"Open" document link can be triggered from another website, the free-text deduction kind is stored
where only fixed codes belong, and the new "planned" count on the Attendance overview is heavy and
can be asked for over and over.

## Findings

### M-1 (Medium) Change rota / change shift can commit half a change

`PostgresUnitOfWork` commits when a handler *returns* a refusal; only a thrown error rolls back.
In `schedule-version.ts` `nextSchedule` inserts and publishes the new rota version **before**
`placeDays` runs. A placement whose `cyclePosition` is at or beyond the rota's cycle length (the
DTO allows up to 365) makes `placeDays` return false; the handler then returns
`conflicted('schedule_change_invalid')` and the transaction **commits**: a stray published rota
version (possibly with some days) stays, the old one is not superseded and nobody is moved. The same
shape exists in `changeShiftHandler`: if a later rota's `nextSchedule` fails, the new shift, the
superseded old shift, the moved roster entries and the rotas already moved are committed.

Who can trigger it: holders of `attendance.schedule.publish`, with a crafted or mismatched request.
Impact: integrity of published rota/shift definitions (duplicate rota visible and assignable). No
cross-tenant or confidentiality impact.

Fix: validate every placement before the first write (`0 <= position < cycleLengthDays`, unique
positions, `ArrayNotEmpty`, `ArrayMaxSize(366)`), and throw (roll back) on any failure after the
first write. Add a test with a bad position that proves nothing was written.

### L-1 (Low) Document "Open" is a GET that performs the audited download command

New route `apps/admin/src/app/documents/[documentId]/file/route.ts` answers a GET by calling
`POST /documents/:id/download`, which the Documents API deliberately made a POST because it writes
an access event. A link on another site (top-level navigation carries SameSite=Lax cookies) can make
an HR user's browser authorise a download and record access events in their name. The attacker
cannot read the file (it opens in the victim's browser, S3 serves it as an attachment).

Fix: refuse unless `Sec-Fetch-Site` is `same-origin` or `none`, or make Open a small POST form /
server action that redirects.

### L-2 (Low) Free-text deduction kind is stored as the treatment code

`defineDeduction` (admin `payroll/actions.ts`) puts HR's typed words into `payrollTreatmentCode`.
Everywhere else treatment codes follow `^[a-z0-9]([a-z0-9._-]{0,62}[a-z0-9])?$`; the payroll
deduction DTO has no pattern or `MaxLength` (column `varchar(64)`), so a typed kind may equal a
reserved treatment (`unpaid-leave`, `loan-repayment`, `provident-fund`) or carry any characters.
Today no calculation reads a deduction's treatment code (the payslip order uses the line code), so
no wrong pay results, but the "codes only" rule is broken.

Fix: keep `payrollTreatmentCode` from the fixed list (`voluntary` for a custom kind) and store HR's
words as a label in metadata; add `Matches` + `MaxLength` to the DTO.

### L-3 (Low) `planned=true` on the attendance dashboard is heavy and repeatable

`GET /attendance/dashboard?planned=true` (needs only `attendance.read`) resolves the plan for up to
1,000 employments on each call and pages up to 2,000 days. Any reader can repeat it. Fix: honour it
only for the dates the overview shows, and cache per tenant + date briefly. `GET /attendance/plan`
is similar but held to `attendance.export`; fine as is.

## Info (no change needed)

1. Change date may be up to 31 days back; days from that date are marked stale, but frozen (paid)
   days stay locked by the recalculation (`day_locked`), so payroll history does not move.
2. Change shift moves roster entries under `attendance.schedule.publish` without
   `attendance.roster.manage`; acceptable as a consequence of the published change.
3. Multi-call admin actions (give a role to up to 50 people, one deduction to several pay groups,
   Settings > Leave combined save) stop at the first refusal and keep the earlier writes; each call is
   authorised by the API. The message should say what was saved.
4. `/attendance/plan` and the planned count silently stop at 1,000 employments.
5. Salary import: the preview JSON from the browser is re-checked on the server (person and pay item
   looked up again, amount and date shape), then `POST /compensation/imports` goes through
   `writeAssignment`, the same rules, grade bounds and approval as a salary entered by hand
   (`compensation.import`). Idempotent `sourceId`.
6. Pay group rename (`PATCH /payroll/groups/:id/name`, `payroll.manage`, version check) and allow
   legal registration on a unit type (`organization.unit-type.manage`, version check, one-way, event
   raised) are correctly guarded.
7. SoftLinks (admin, /me, /team) only take over same-origin, same-path links and GET forms; other
   clicks are left to the browser. The sign-in redirect uses the server's configured sign-in address
   with a path-only `returnTo` that Identity checks again; loop guard once a minute per tab.

## What was checked

- Attendance: `PATCH /attendance/shifts/:id`, `PATCH /attendance/schedules/:id`
  (`definition-change.use-case.ts`, `schedule-version.ts`), version checks, supersede, assignment and
  roster moves, stale marking; `GET /attendance/plan` (export, 31 days, 1,000 people); dashboard
  planned / withoutDay; punch time on missing-punch exceptions (event looked up tenant-scoped and only
  shown when it belongs to the same employment); comma-separated exception kinds (parameterised
  `any($n::text[])`); rota month-grid import (2,000 rows, 10 at once, each row through the roster API).
- Organization: allow legal registration on a unit type.
- Payroll: rename pay group; deductions with free-text kind sent to several pay groups.
- Admin server actions: salary import + template download, salary grades and steps, pay item add +
  publish, Settings > Leave combined save, Documents Open / Check / New version, give role to many.
- Client: SoftLinks, GoToSignIn, refresh 4xx handling, calendar components (client only).

Reviewer: Claude (thread "Review today's Work fixes security"). Requested by Tamer.
