# Security review: Work attendance audit fixes (munaxa-work#145)

- Date: 9 December 2026
- Pull request: https://github.com/munaxa/munaxa-work/pull/145 (branch `claude/project-thread-gy57dp`)
- First pass at `f21450e`; re-review of the fix commit `012a5a7`, final head checked at `5d60eac`
- Owner approval for the change itself: Tamer, 9 Dec, "Fix everything in the report" (independent attendance audit)
- Reviewer did not merge #145. The building thread "Fix Work attendance calculation defects" merges.

## Result

| Severity | First pass (`f21450e`) | After `012a5a7` |
|---|---|---|
| Critical | 0 | 0 |
| High | 1 | 0 (fixed) |
| Medium | 1 | 0 (fixed) |
| Low | 3 | 0 open (2 fixed, 1 accepted) |
| Info | 5 | 5 |

**0 open Critical, High or Medium. Nothing from this review blocks merge** once CI is green on `012a5a7`.

## What was reviewed

1. Migration `20261209220000_attendance_audit_fixes`: new policy and day columns, snapshot day lines,
   time-event immutability trigger, NOLOGIN role `work_attendance_housekeeper` and
   `SECURITY DEFINER app_attendance_housekeeping_tenants()`.
2. Hourly machine-context job `apps/api/src/attendance/attendance-housekeeping.ts` and
   `attendanceHousekeeping` / `openExpectedDays` in `packages/modules/attendance/src/application/expected-days.ts`.
3. Cross-module calendar read `apps/api/src/attendance/attendance-calendar.ts` under the service grant
   `organization.calendar.read`.
4. Punch-time trust for offline, import, manual sources (`occurredAtOf`, backlog window) in
   `domain/time-event.ts`, and overnight date attribution in ingestion.
5. Namespaced idempotency keys (`eventKeyFor`, import row keys).
6. Freeze, correction, approval and payroll deduction changes for authorization side effects.
7. Who holds the permissions involved (munaxa-identity `artifacts/work-roles.json`): `work-hr-officer`
   and `work-hr-admin` hold `attendance:event:record` and `attendance:import`; `work-employee` holds
   `attendance:event:record-own`.

## Findings

### H-1 (High, FIXED in `012a5a7`) Employee could choose their own punch time

`occurredAtOf` trusted the client's `reportedAt` whenever `capturedOffline` was true, up to the policy
backlog (default 168 h). Both fields come from the employee's own request (`POST /me/attendance`,
`my-attendance.dto.ts` to `recordMyPunchHandler`). Any employee could send a clock-in at 08:00 after
arriving at 09:30, or add yesterday's missing clock-in, and no exception was raised (the event was not
"timed by server"). Before #145 such a punch was re-timed to receipt. Because Payroll now deducts
absence minutes, this was direct pay impact, and it undid the owner's 9 Dec decision that only HR
corrects punches.

Fix verified: sources `web`, `mobile`, `api` with `capturedOffline` are believed for at most 24 h
(min of the policy and 24), older is refused `event_too_old`; when such a punch's own time is used
beyond the tolerance, `calculation-inputs.ts` sets `selfReportedSkewSeconds` and
`calculation-exceptions.ts` raises a **blocking** `clock_skew` with the skew minutes, so the day
cannot be approved or frozen until HR resolves it, and nobody resolves their own exception
(`day.use-case.ts`). Device and import paths unchanged.

### M-1 (Medium, FIXED in `012a5a7`) HR officer could backdate their own punches

Sources `manual` and `import` were also trusted back 7 days, and `attendance.record-event` / import
had no own-employment check. An HR officer could record punches for their own employment at a past
time, skipping the correction workflow and the own-day rule #145 added. Fix verified:
`recordEventHandler` refuses `manual` or `import` for the caller's own employment
(`own_punch_after_the_fact`) before anything is written; import rows go through the same handler.

### L-1 (Low, FIXED) Immutability trigger left columns open

The first trigger froze ten columns but not `deleted_at` (every read filters `deleted_at is null`, so
an UPDATE could still hide a punch), `captured_offline`, `clock_skew_seconds`, `zone`,
`work_site_id`, `metadata`. Now the whole row is compared as JSON minus bookkeeping
(`updated_at`, `updated_by`, `version`) and location; location may only be set to null (retention).
No product code updates or deletes time events (checked). Builder verified on PostgreSQL.

### L-2 (Low, FIXED) Correction time not tied to its day

After #145 a correction event is dated by the correction's `attendanceDate` with no check that the
proposed time is near that date. Now `correctionTimeFits` requires the time within the day's local
start minus 12 h to the next day's start plus 12 h, in request and direct correction
(`correction_time_outside_day`).

### L-3 (Low, ACCEPTED) Key format change

Idempotency keys are now `k:<employment>:<kind>:<sha256>`. A client retry that straddles the deploy
would not match the old key and be stored twice. Rare, visible as a duplicate punch; accepted.

### Info

- I-1 The housekeeper role and `SECURITY DEFINER` function follow exactly the pattern reviewed for
  `20261209160000` (missed-punch scheduler): NOLOGIN, NOBYPASSRLS, `SET` without `INHERIT` for the
  migrator, temporary `CREATE` revoked, fixed `search_path` with `pg_temp` last, EXECUTE not PUBLIC,
  RLS policy limited to published, not deleted policies, returns tenant identifiers only.
- I-2 The function returns at most 5,000 tenants and each run opens days for at most 500 active
  employments per company; larger customers rely on the freeze path, which opens every day of the period.
- I-3 The calendar read fails closed ("no calendar"), and a nested service grant throws and is caught,
  so a read made inside another grant silently falls back to the schedule and UTC. Correctness only.
- I-4 The own-day rule uses the caller's primary employment, like the existing direct-correction rule;
  a person with two employments is only covered on the primary one.
- I-5 `scripts/attendance-benchmark-data.mjs` `clean` uses DELETE on time events and will now be
  refused by the trigger (dev tool only; tests use TRUNCATE).

## Re-review evidence

- `git diff f21450e..012a5a7` read for `time-event.ts`, `ingest.use-case.ts`, `calculation-exceptions.ts`,
  `calculation-inputs.ts`, `correction-event.ts`, the migration trigger.
- Builder's test report: attendance 161 tests pass including PostgreSQL, API attendance + payroll 78,
  3 new review tests, Standards job clean after file splits (no behaviour change).
- `012a5a7..5d60eac` (f905fcb mirrors the new columns in `schema.prisma`; 5d60eac moves calculation/policy types into `*-types.ts`) changes no security behaviour; the H-1, M-1, L-1, L-2 fixes are still present at `5d60eac`.
- CI on the final head had not finished when this report was written; the building thread merges only on green.
