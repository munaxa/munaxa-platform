# Munaxa Work: Independent Attendance Calculation Audit and Findings Challenge

- **Date:** 9 December 2026
- **Requested by:** Tamer (thread "Audit Work attendance independently")
- **Repository:** `munaxa/munaxa-work`, branch `claude/project-thread-gy57dp` = `origin/main` = commit `c7a8b7bf8864b854221ccf015dc5103790c8647b` (PR #143, 9 Dec 19:11 UTC)
- **Mode:** strictly read-only. No repository file was edited, created or deleted. No branch, commit, PR, migration, install, formatter, deploy or AWS action.
- **Method:** source reading of the full runtime path, plus **end-to-end execution of the real application code** (dispatcher → ingestion → in-memory stores → recalculation → read-day → freeze → read-snapshots) from a pristine `git archive` copy in `/tmp/audit/ws`, with no dependencies installed. The scenario scripts are kept beside this report in `evidence-scripts/` so every number below can be re-run.

---

## A. Executive verdict

**Not production-ready: there are critical defects. Do not connect Attendance to production Payroll yet.**

The calculation core (`calculate()` in `domain/calculation.ts`) is clean, pure, integer-minute, deterministic and well documented. A single day with both punches on the same civil date, a published policy and a schedule is calculated correctly. Everything around that core has defects that produce materially wrong attendance and, once connected, wrong pay:

1. **Night shifts cannot work.** The clock-out of a 22:00 to 06:00 shift is filed under the next date. Both days come out as 480 minutes absent with blocking exceptions. HR **cannot fix it either**, because the correcting punch is filed under the next date too (proven, scenario F1d).
2. **Any punch that reaches the server more than 5 minutes late is re-timed to when it arrived.** This covers offline phone punches, device exports and CSV imports. An offline 17:00 clock-out uploaded at 08:00 the next morning produced **1,440 worked minutes and 900 overtime-candidate minutes**. An import of yesterday's 08:00 to 17:00 produced **0 worked, 540 absent and "late 1,680 minutes"** (scenarios S24 and IMP).
3. **Payroll's "unpaid absence" deduction reads the wrong field.** It deducts `unpaidMinutes`, which in Attendance means *unpaid break minutes taken*, and ignores `absenceMinutes` entirely. Employees who punch their lunch break lose pay. Employees who are absent lose nothing. Unpaid leave from Leave is also dropped whenever an attendance snapshot exists (`payroll/domain/deductions.ts:164-166`).
4. **A no-show day does not exist.** An attendance day row is only created by a punch, a correction or a roster entry. An employee who never punches has no day, no absence and no exception. They are not even counted as "expected" on the dashboard (S13).
5. **Frozen and approved history is not protected.** Recalculating an approved day with no change silently turns it back to `calculated`. An HR correction or a back-dated policy publish unlocks a `locked` (frozen) day without refusal. Freeze accepts unapproved days, and Payroll is never told how many days were unapproved.

Today the payroll damage is **latent, not live**. There is no admin screen or scheduler that freezes attendance periods, and Payroll proceeds without attendance when no snapshot exists (`attendance_snapshot_missing` is declared but never raised). So current payroll runs use Leave only. The moment anyone calls `POST /attendance/periods/freeze`, defect 3 starts deducting pay.

Existing tests: **115 of 115 attendance unit and application tests pass**. They pass because they test the defects as intended behaviour (the overnight test asserts `missing_clock_out`) or use unrealistic inputs (the offline test flushes inside the 5-minute tolerance).

---

## B. Previous findings verification

| # | Finding | Verdict | Severity | Evidence | Explanation |
|---|---|---|---|---|---|
| 1 | Overnight shift events attributed to different dates | **Confirmed, and worse than reported** | Critical | `ingest.use-case.ts:118` `attendanceDate = civilDateAt(reportedAt, zone)`; `time-event.repository.ts:71` `where … attendance_date = $3`; `recalculate.use-case.ts` `countedEvents` reads one date; `correction.use-case.ts:205` files correction events by their own civil date; `attendance-shifts.test.ts:70-103` **asserts the defect** | Runs S11, F1b, F1c, F1d, S12. A 22:00 to 06:00 night gives day D: worked 0, absent 480, `missing_clock_out` (blocking). Day D+1: worked 0, absent 480, `missing_clock_in` (blocking) plus a bogus `early_departure` of 1,440 minutes. HR adding the 06:00 clock-out for D files it under D+1 and leaves D unchanged (F1d). The unused helper `minutesFromMidnight` ("makes an 02:00 punch belong to the previous day's night shift", `zoned-time.ts:167`) shows the fix was designed and never wired. The previous auditor was right that the unit test feeds both events directly (`attendance-rules.test.ts:213`). They missed that the end-to-end test also exists and asserts the broken outcome. |
| 2 | Unpaid break, expected minutes, absence, overtime baseline | **Confirmed, with a second inconsistency** | High | `shift.ts:229` `request.expectedMinutes ?? span` (the comment on `DefineShift.expectedMinutes` says "less any unpaid break the segments declare", but the code does not subtract it); `calculation.ts:149, 199, 226` | 08:00 to 17:00 with a 30-minute unpaid break, punched: expected 540, worked 510, **absence 30** (S2). Absence is right only if the admin types `expectedMinutes: 510` (S2b). Second problem: the break is deducted **only if the employee punches it**. With no break punches, worked is 540 and absence 0 (S2c). Skipping the break with expected 510 gives 30 minutes of overtime candidate (F2-5). Absence and overtime use the same baseline (`expected`), so they are consistent with each other. The baseline itself is wrong by default. |
| 3 | Flexible shift: explicit core hours ignored | **Confirmed** | Medium | `calculation.ts:271-280` `coreStart = start + flexWindowMinutes`, `coreEnd = end − flexWindowMinutes`. `coreStartLocal`/`coreEndLocal` are validated (`shift.ts` `checkedCore`) and stored (`definition-rows.ts:62, 94`) but never read by the calculation | Flex 60, core 10:00 to 15:00: arriving 09:30 is flagged `late_arrival` 30 (measured from 09:00). Arriving 09:59 is flagged late 59. Leaving at 15:00 (core end) is flagged `early_departure` 60 (measured from 16:00) (S9b, S10b). Only one core time configured: refused (`core_hours_incomplete`). Core across midnight: the calculation never sees it, so it cannot be wrong or right. Grace adds to the derived core (`lateAfter = graceIn + lateTolerance`). Absence stays measured against the full 540, so a flexible worker inside the window but short of 9 hours still accrues absence. |
| 4 | Unscheduled employees classified as rest | **Confirmed, and it reaches Leave and overtime pay** | High | `expectation-resolution.ts:173-179` `dayKindOf`: no roster and no shift gives `'rest'`. `'unscheduled'` is only produced when **no policy** is in force (`working-day-query.ts` `unscheduled()`) | An employee with no schedule: every day `rest` (S30a, working-days query `rest,rest,…`). This does not create false absence. But (a) Leave's calendar fallback only engages on `'unscheduled'` (`leave/…/working-calendar-fallback.ts:103`), so once a tenant publishes an attendance policy, leave requests for unscheduled staff are refused as `request_covers_no_working_date`; (b) overtime claims for them are classified as rest-day overtime (`leave/…/payroll-overtime.ts` `dayKindOf`), which Payroll prices at the 150% rest-day rate instead of 125%. In the other direction, work on a **schedule** rest day (no roster entry) is labelled `unscheduled_attendance` (warning), not `rest_day_work` (S17). Only a **rostered** rest day gives `rest_day_work` (S17b). |
| 5 | Duplicate-punch helper and duplicate window not connected | **Confirmed** | Medium | `pairing.ts:185` `nearDuplicates` is referenced only by `attendance-domain.test.ts:241`. `duplicateWindowSeconds` is stored and validated but never read. `duplicate_punch` exception kind is never raised | Same key twice: one event (S22a, correct). Same device resend, same `reportedAt`, no key: one event via digest key (S22c, correct). A second press 30 s later, or the same instant from a second reader: two events, then `missing_clock_out` **blocking** (wrong label, S22b, S22d). New: the idempotency key is **not namespaced** on `record-event`/API/import. Reusing a key for a different employee or a different kind silently returns the first event and drops the new punch (K1, K2). Request dedupe works; event-level duplicate detection does not exist; sequence validation exists but mislabels. |
| 6 | Rounding: raw and rounded minutes not kept separately | **Confirmed** | Medium | `calculation.ts:199` rounds once and stores only the rounded `workedMinutes`. `attendance-policy.ts` `roundMinutes` doc says "the day records the raw worked minutes beside it", which is **false**: no raw field exists in `CalculationResult`, `AttendanceDayState`, `day-rows.ts` or the migration | Raw 547 with nearest/15 is stored as 540, and the 7 minutes cannot be recovered except by re-pairing the events (F6). Overtime is not rounded separately: 8 raw overtime minutes become 15 overtime candidate with nearest/15. With up/15, 533 is stored as 540 while `late_arrival` 7 is still raised. The rounding table for down/up/nearest at 1/5/10/15 is correct arithmetic (section D). Raw time can be recomputed from immutable events while those events and the policy version are unchanged, so it is reproducible in principle but not recorded. |

---

## C. Additional findings (new)

### Critical

**C-1 Late-arriving punches are re-timed to server receipt; offline, device export and import are broken.**
`time-event.ts:124-127`: if `|reportedAt − receivedAt| > clockSkewToleranceSeconds` (default 300), `occurredAt = receivedAt`. Meanwhile the **attendance date is taken from `reportedAt`** (`ingest.use-case.ts:118`), the value just distrusted. The mobile queue deliberately sends the tap time and `capturedOffline: true` (`apps/mobile/lib/src/app/punch_queue.dart:70, 170`). `capturedOffline` is stored but never consulted. Import (`transfer.use-case.ts:111-117`) goes through the same path.
- S24: clock-out tapped 17:00 offline, uploaded 08:00 next day → stored 08:00 next day on day D → **worked 1,440, overtime candidate 900**.
- IMP: import of yesterday's 08:00 and 17:00 → both stored at import time → **worked 0, absence 540, late 1,680**.
- There is no impossible-duration guard, so a 24-hour or 10-day "day" is accepted (S25 produced 14,880 minutes).
- The existing offline test flushes inside the tolerance, so it cannot catch this (`attendance-edge-cases.test.ts:147`).

**C-2 Payroll deducts unpaid *break* minutes as unpaid absence, ignores absence, and drops Leave's unpaid days.**
`payroll/domain/deductions.ts:164-166` uses `inputs.attendance.unpaidMinutes`. Attendance defines that field as `worked.breaks − worked.paidBreaks` (`calculation.ts:234`). `absenceMinutes`, `regularCandidateMinutes` and `workedMinutes` are carried into the snapshot and never read (grep of `packages/modules/payroll/src`). When attendance is present, Leave's `unpaid` lines are not used ("never added together"). The denominator falls back to `days × 1,440` because nothing sets `scheduledMinutesInPeriod`.
Worked example, May 2026 (31 days), monthly gross 600.000 JOD, 21 working days with a punched 30-minute unpaid lunch, 2 full days absent, 1 day unpaid leave:
- Deducted: 600 × (21 × 30) / (31 × 1,440) = 600 × 630 / 44,640 = **8.468 JOD** for lunch breaks.
- Expected: 0 for lunch breaks. Absence and unpaid leave for 3 days at the group's daily basis (for example 600 / 31 × 3 = 58.065 JOD on a calendar-day basis; the basis is the employer's or country pack's choice).
- Actual for absence and unpaid leave: **0**.

**C-3 Days with no punches never exist, so absence is never recorded.**
Days are opened only by ingestion (`ingest.use-case.ts` `touchDay`), corrections (`correction.use-case.ts` `markDayStale`) and roster entries (`assignment.use-case.ts` `markDay`, called from `roster.use-case.ts:100`). `activeEmployments` exists on the port and is never called. S13: an employee scheduled 08:00 to 17:00 who never punches has **no attendance day at all** (`not_found`). The dashboard's "expected" counts existing rows only (`attendance-queries.ts:334`), so the no-show is invisible. The freeze sums only existing rows, so the month's absence is understated by every full-day no-show.

**C-4 Overnight shifts cannot be corrected by HR** (part of Finding 1, listed separately because it blocks the workaround). `writeCorrectionEvent` files the event under `civilDateAt(proposedOccurredAt)` (D+1) while `markDayStale` marks `correction.attendanceDate` (D). An amendment that moves a punch across midnight also breaks supersession, because `live()` only filters superseded events inside one date's list.

### High

**H-1 Full-day leave is calculated as absence on first calculation.** `recalculate.use-case.ts:284` uses `state.expectedMinutes`, the **previous** calculation's value, which is 0 for a new day. S15: first calculation `leave applied/0, absence 540`. Only an explicit second recalculation gives `applied/540, absence 0`. The day is not stale after the first pass, so the batch reconciliation never repairs it.

**H-2 Recalculation reopens signed-off history.**
- `recalculateOne` calls `applyCalculation` even when the digest is unchanged, and that sets `state: 'calculated'` for any non-locked day (`attendance-day.ts:169`). S28a: recalculating an approved, unchanged day turns it back to `calculated`.
- A locked day with a different digest is recalculated and unlocked (`attendance-day.ts:136`). S29: HR direct correction on a **frozen, locked** day is accepted (`applied`), the day becomes `calculated` with 120 overtime-candidate minutes, and a re-freeze produces sequence 2.
- `publish-policy` marks every day from `effectiveFrom` stale (`roster.use-case.ts:211`) and nothing prevents a back-dated `effectiveFrom`. The policy id is in the digest, so a back-dated policy unlocks every frozen month on the next recalculation.
- Nothing ties this to Payroll finalization. A finalized payroll's attendance snapshot stays as it was, and the new sequence is only noticed by an open run's reconciliation.

**H-3 Freeze and snapshot are too weak for payroll.**
- `freeze-period` refuses only stale days. It freezes unapproved days and days with blocking exceptions (S29: 2 of 3 unapproved; FZ: open `missing_clock_out`).
- Payroll blocks on `blockingExceptions > 0` and `leaveState = unknown`, but `daysUnapproved` is not in `AttendanceFacts`, so an entirely unapproved month is payable.
- The snapshot digest is the first 8 characters of each day digest concatenated and cut to 64 characters (`snapshot.use-case.ts:166`), so **only the first 8 days of a month are fingerprinted**.
- The snapshot holds totals only: no per-day lines, no split of rest-day and holiday minutes, no overtime by day kind. Payroll cannot apply the 125% and 150% split from Attendance facts.
- Exact period match is required (`period_start = $2 and period_end = $3`), so a snapshot frozen for 15 to 31 May is not found for a 1 to 31 May run.
- There is no admin screen and no scheduled job for freeze, and `attendance_snapshot_missing` (`payroll-vocabulary.ts:214`) is never raised.

**H-4 Tenant time zone is hard-coded to UTC.** `expectation-resolution.ts:47` `DEFAULT_ZONE = 'UTC'`. The comment says it is "read from Organization's published settings", but it is not. Every employee without a schedule assignment, and every day-opening fallback (`correction.use-case.ts:242`), uses UTC. For Jordan (UTC+3), a punch from 00:00 to 02:59 local is filed on the previous date (S30a: 01:30 Amman filed under 3 May, clock-out on 4 May, both days broken). The termination check also uses the UTC date (S26b: a 01:30 punch the day after termination was accepted).

**H-5 Idempotency key collisions silently drop punches.** `time-event.ts:251` `k:<key>` is unique per tenant only. The API/import/device path does not prefix the employment or kind (self-service does: `own:<employment>:<clientKey>`). K1: a different employee's punch with a reused key returns the first employee's event as `alreadyRecorded: true`. K2: a clock-out with the clock-in's key is swallowed. Import keys `s:import:<sourceReference>` ignore the file or source label, so two device files that both number rows from 1 skip each other's rows.

### Medium

| ID | Issue | Evidence |
|---|---|---|
| M-1 | Exceptions mislabelled: an open break before clock-out becomes `missing_clock_out`; two clock-outs give `missing_clock_in`; an overnight clock-out gives `early_departure` 1,440 | F2-9, F2-10, P2, S11 |
| M-2 | `late_event_after_approval` is raised on every future recalculation of a once-approved day that has any events, because `approvedAt` is never cleared and the check is `wasApproved && events.length > 0` (`calculation.ts:298`). It also fires for HR's own deliberate correction | S28, S29 |
| M-3 | No public-holiday source. Holidays exist only as per-employee roster entries; Organization's calendar is not read by Attendance (`roster.use-case.ts:23-27`). 25 May (Independence Day) is a normal working day unless HR rosters every employee | S18b |
| M-4 | No automatic reconciliation. Stale days are recalculated only by the employee's own punch, an HR correction, or the manual Recalculate button. Leave approvals need an explicit `reconcile-leave` | `recalculate.use-case.ts`, no scheduler found in `apps/api` or `deploy` |
| M-5 | Punches before employment start are accepted (S25). Termination is checked on the UTC date | `ingest.use-case.ts:102-111` |
| M-6 | Overlapping published policies are not prevented. `policyOn` takes the first match in `effective_from desc` order | `attendance-policy.ts` `policyOn`; `roster.repository.ts:123` |
| M-7 | Grace and tolerance only suppress the exception; the late minutes still count as absence (S4b: no exception, absence 10). Early arrival before shift start is counted as overtime candidate with no cap or approval window (S8c: 07:00 arrival gives 60) | `calculation.ts` `punctuality`, `bucketsOf` |
| M-8 | Event immutability is by convention only: no database trigger, and `deleted_at` exists on `attendance_time_event` | migration `20260810140000_attendance` |
| M-9 | Separation of duties: `approve-day` and `resolve-exception` (waive) have no own-day check, unlike `correct-directly` | `day.use-case.ts:39, 119` |
| M-10 | Split shift default `expectedMinutes` includes the unpaid gap (08:00 to 20:00 split 4 + 4 gives expected 720, absence 240) | S19b |
| M-11 | Digest omits `CALCULATION_VERSION` and employment dates, so an engine change or an employment date change does not mark days stale | `calculation.ts:369` |

### Low

- L-1 Full-day leave plus a full worked day raises no exception, so leave is consumed and the day worked (S15c).
- L-2 Partial-day leave does not suppress the matching `early_departure` warning (S16).
- L-3 Overtime claims cannot cross midnight (`leave-claim.ts:138` refuses `end <= start`).
- L-4 DST: a spring-forward night is 420 worked against an authored 480, so 60 absence. Not relevant to Jordan today (Asia/Amman is fixed UTC+3; checked offsets 180/180 for January and July 2026).
- L-5 Punch purposes (`hourly_leave`, `overtime`, from work#120) are stored as metadata and ignored by the calculation.

### Things that are correct (checked, not assumed)

Pure, deterministic calculation with an inputs digest; integer minutes; zone-correct `shiftBoundsOn` including DST; ordering by `occurredAt` (S23 out-of-order arrival: correct 540); idempotent same-key retry and concurrent race handling (`ingest.use-case.ts` 23505 path); immutable events with correction by supersession; Leave "unknown" kept distinct from "none" (S14: `absence_pending_explanation`); multiple clock-ins do not extend the day; geofence keeps only the site id; Arabic and English locales have the same 333 keys.

---

## D. Numerical validation (30 required scenarios)

All "actual" values are from executing the repository code end to end (`evidence-scripts/s1.ts` to `s7.ts`), not from reading tests. Defaults: zone Asia/Amman, policy inert (no rounding, no tolerance, threshold 0), Leave answers "no leave", schedule Sun to Thu 08:00 to 17:00, test date Mon 4 May 2026.

| # | Scenario and inputs | Expected (independent arithmetic) | Actual | Difference | Verdict |
|---|---|---|---|---|---|
| 1 | 08:00 to 17:00, no break | span 540; worked 540; absence 0; OT 0 | exp 540, worked 540, abs 0, OT 0 | none | Pass |
| 2 | Same with 30 min unpaid break 12:00 to 12:30, break punched | required 540 − 30 = 510; worked 540 − 30 = 510; absence 0; unpaid break 30 (not payable, not absence) | exp **540**, worked 510, **abs 30**, unpaid 30 | absence +30 | **Fail** (passes only with `expectedMinutes: 510` typed in) |
| 2c | Same, break not punched | worked 510 (scheduled unpaid break), or exception for missing break | worked **540**, abs 0 | +30 credited | **Fail** |
| 3 | 30 min paid break, punched | worked 540 (paid break credited); absence 0 | worked 540, paid break 30, abs 0 | none | Pass |
| 4 | In 08:10, out 17:00 | worked 530; late 10; absence 10 | worked 530, late 10, abs 10 | none | Pass |
| 5 | In 08:30, out 17:00 | worked 510; late 30; absence 30 | worked 510, late 30, abs 30 | none | Pass |
| 6 | In 08:00, out 16:30 | worked 510; early 30; absence 30 | worked 510, early 30, abs 30 | none | Pass |
| 7 | Out 18:00 | worked 600; OT candidate 600 − 540 = 60 | worked 600, OT 60 | none | Pass |
| 8 | Out 19:00 (threshold 30 variant) | OT 120; with threshold 30: OT 660 − 570 = 90, regular 570 | OT 120; threshold: OT 90, regular 570 | none | Pass |
| 9 | Flex 08:00 to 17:00, window 60, core 10:00 to 15:00; in 08:45 out 17:45 | worked 540; not late; absence 0 | worked 540, no exception | none | Pass |
| 9b | Same shift; in 09:30 out 15:00 | inside core: not late, not early; worked 330; absence 540 − 330 = 210 | worked 330, abs 210, **late 30, early 60** | 2 false exceptions | **Fail** (Finding 3) |
| 10 | Same shift; in 10:30 out 17:00 | late against core start 10:00 = 30; worked 390; absence 150 | worked 390, abs 150, **late 90** | late +60 | **Fail** |
| 11 | Night 22:00 to 06:00 | one day, worked 480, absence 0 | D: worked 0, abs 480, missing out; D+1: worked 0, abs 480, missing in, early 1,440 | −480 worked, +960 absence over two days | **Fail** |
| 12 | Night with break 23:45 to 00:15 (or 02:00 to 02:30) | worked 480 − 30 = 450 | D: worked 0, abs 480; D+1: worked 0, abs 480, invalid break punches | −450 worked | **Fail** |
| 13 | Scheduled, no punches, leave none | day exists; absence 540; `absent_unexplained` | **no day at all** (not_found). With a roster entry forcing the day: abs 540, `absent_unexplained` | absence never recorded | **Fail** |
| 14 | Same, leave unknown | absence 540 pending; `absence_pending_explanation` | (with roster) abs 540, `absence_pending_explanation` | none once day exists | Pass (with C-3 caveat) |
| 15 | Approved full-day leave, no punches | leave 540; absence 0 | 1st calc: **leave applied/0, absence 540**; after explicit 2nd recalc: leave 540, abs 0 | +540 absence until manual recalc | **Fail** |
| 16 | Partial leave 240; worked 08:00 to 13:00 | worked 300; leave 240; absence 540 − 300 − 240 = 0 | worked 300, leave 240, abs 0, plus early-departure warning 240 | spurious warning | Pass (L-2) |
| 17 | Work Fri (schedule rest) 09:00 to 13:00 | rest-day work 240; flagged as rest-day work | worked 240, OT 240, **`unscheduled_attendance` warning** | wrong classification | **Fail** (rostered rest: `rest_day_work`, Pass) |
| 18 | Work on holiday (rostered) 08:00 to 17:00 | holiday work 540 | worked 540, OT 540, `holiday_work` | none | Pass. Unrostered 25 May: treated as a normal working day (**Fail** for legal holidays) |
| 19 | Split 08:00 to 12:00 + 16:00 to 20:00, expected 480 | worked 480; absence 0 | worked 480, abs 0 (default expected: exp 720, abs 240) | default wrong | Pass only with authored expected |
| 20 | Missing clock-out (in 08:00) | blocking; worked unknown; absence not asserted | `missing_clock_out` blocking, worked 0, abs 540 | absence 540 stated for an unknown day | Partial pass |
| 21 | Missing clock-in (out 17:00) | blocking | `missing_clock_in` blocking, abs 540 | same | Partial pass |
| 22 | Duplicate punch: same key; then 08:00 from second reader | one event for the key; second reader flagged `duplicate_punch` for review | key: one event (OK). Second reader: 3 events, **`missing_clock_out` blocking**, no duplicate flag | wrong exception | **Fail** |
| 23 | Out-of-order arrival (out sent before in) | worked 540 | worked 540, no exceptions | none | Pass |
| 24 | Offline clock-out 17:00 uploaded 08:00 next day | worked 540 | stored at 08:00 D+1; **worked 1,440, OT 900** | +900 | **Fail** |
| 25 | Joins 15 May; punch on 11 May | punch refused or flagged | accepted, day calculated (`rest`, unscheduled attendance) | not refused | **Fail** (M-5) |
| 26 | Ends 20 May; punch 21 May 08:00 / 01:30 local | refused | 08:00 refused (`employment_ended`); **01:30 local accepted** (UTC date check) | edge accepted | Partial |
| 27 | Schedule 08 to 17 until 10 May, 10 to 19 from 11 May | 11 May: no lateness at 10:00 | Overlap refused until the old assignment is ended; after end + assign, 11 May recalculated: no exception | none | Pass |
| 28 | Approved day, HR moves out 17:00 to 18:00 | day back to review; OT 60; approval cleared | state calculated, OT 60, warning `late_event_after_approval`. Also an unchanged recalc of an approved day un-approves it | un-approve on no change | Partial (H-2) |
| 29 | Freeze May (1 of 3 days approved), then correction on locked day, re-freeze | freeze refused or flagged; locked day protected; correction goes to a later period | freeze OK with 2 unapproved; correction on **locked** day applied; day unlocked; seq 2 worked 1,740 | history not protected | **Fail** |
| 30 | Time zone and DST | Amman punch 01:30 on own date; DST nights real elapsed | Scheduled employee: correct local date (existing test). **Unscheduled: filed under UTC previous date** (S30a). London spring night: worked 420, exp 480, absence 60. Amman offset 180 all year | UTC default | **Fail** (H-4); DST arithmetic Pass |

**Finding 2 sub-cases** (shift 08:00 to 17:00, 30-minute unpaid break, default expected 540):

| Case | Independent expected | Actual | Verdict |
|---|---|---|---|
| Leaves 16:30 | worked 480; absence 30 (510 − 480) | worked 480, **abs 60** | Fail (+30) |
| Leaves 17:30 | worked 540; OT 30 (beyond 510) | worked 540, OT 0, abs 0 | Fail (−30 OT) |
| Until 18:00 | worked 570; OT 60 | worked 570, OT 30 | Fail (−30 OT) |
| 45-min break | worked 495; absence 15 | worked 495, **abs 45** | Fail (+30) |
| Skips break (expected 510 authored) | worked 540 or 510 per policy; flag skipped break | worked 540, OT 30, no flag | Policy gap |
| Paid 30 break, takes 45 | worked 525; absence 15 | worked 525, abs 15 | Pass |
| Paid 15 + unpaid 30 | worked 510; absence 0 | worked 510, **abs 30** | Fail (+30) |
| Break start, no end | blocking "missing break end" | `missing_clock_out` blocking, break not deducted | Fail (label) |
| Break end without start | invalid punch | `invalid_punch` warning, worked 540 | Pass |
| Reversed break punches | invalid | `invalid_punch` + `missing_clock_out` | Partial |

**Rounding (Finding 6)**, `roundMinutes` on raw 527 / 547 / 7 / 8:

| Mode / step | 527 | 547 | 7 | 8 |
|---|---|---|---|---|
| down 5 / 10 / 15 | 525 / 520 / 525 | 545 / 540 / 540 | 5 / 0 / 0 | 5 / 0 / 0 |
| up 5 / 10 / 15 | 530 / 530 / 540 | 550 / 550 / 555 | 10 / 10 / 15 | 10 / 10 / 15 |
| nearest 5 / 10 / 15 | 525 / 530 / 525 | 545 / 550 / 540 | 5 / 10 / 0 | 10 / 10 / 15 |

The arithmetic is correct (step 1 is the identity). Negative differences cannot reach rounding (`Math.max(0, …)`). Rounding is applied to the day total only, so a day that crosses midnight is rounded as one total.

---

## E. Jordanian legal compatibility

Primary source: Labour Law No. 8 of 1996 as amended, Ministry of Labour English text ([mol.gov.jo PDF](https://www.mol.gov.jo/ebv4.0/root_storage/en/eb_list_page/labor_law_no_8_of_1996.pdf)); the page lists article effective dates including 14/06/1996, 16/05/2004, 16/05/2019 and 15/06/2023. Cross-reference: [ILO NATLEX entry](https://natlex.ilo.org/dyn/natlex2/r/natlex/fe/details?p3_isn=45676). The English text is a translation; the Arabic Official Gazette text governs, and I could not compare them article by article.

| Requirement | Source (article) | What the law says | Can Attendance represent it today? | Implication |
|---|---|---|---|---|
| Normal hours | Art. 56(a) | Max 8 h/day, 48 h/week; meal and rest time not counted | Daily yes (`expectedMinutes`). **No weekly total anywhere** | Weekly overtime over 48 h cannot be detected. Default expected includes unpaid breaks, against the "not counted" rule (Finding 2) |
| Redistributed hours | Art. 56(b) | Weekly hours may be redistributed up to 11 h/day | Per-day shifts can express it | Needs a weekly 48 h baseline and an 11 h/day check |
| Mandatory overtime limits | Art. 57 | Specific cases, max 30 days/year, max 10 actual hours/day | No | Needs an annual counter and a daily cap check, a country-pack rule |
| Exempt categories | Art. 58 | Management/supervisory and travelling roles excluded from hours rules | No employment category is visible to Attendance (by design, ADR-0051) | Country pack needs the employment category from Employment |
| Overtime pay | Art. 59(a) | With consent; not less than 125% | Candidate minutes only; consent and approval live in Leave claims, not linked to attendance | Attendance gives facts; Compensation/Payroll pay. Today overtime is paid from claims with no check against worked time |
| Rest day and holiday work | Art. 59(b) | Not less than 150% on weekly rest, religious and official holidays | Only via roster `rest`/`holiday`; schedule rest days are labelled `unscheduled_attendance`; snapshot has no split | Snapshot must carry minutes by day kind |
| Weekly rest | Art. 60 | Friday unless the work requires otherwise; may be accumulated within a month | Schedule cycle can express Friday rest | No check that a rest day was granted in each week |
| Annual leave | Art. 61 | 14 days, 21 after 5 years; holidays and weekends not counted | Leave module; Attendance overlays approved leave minutes | Full-day leave defect H-1; working-day counting depends on Finding 4 |
| Sick leave | Art. 65 | 14 days full pay per year, renewable 14 for inpatients | Leave module | Attendance only needs the leave overlay |
| Official holidays | Art. 59(b), Art. 61 | Official and religious holidays are declared by the government each year | **No calendar**; per-employee roster only (M-3) | Needs a country-pack holiday calendar feeding expectations |
| Night work | Art. 69(b) (effective 15/06/2023 per MoL text); Art. 75(b) | Minister's instructions protect night-shift workers; juveniles may not work 20:00 to 06:00 | Night shifts are broken (Finding 1); no night-minute bucket; no age visible | Needs night-minute facts and a juvenile check from Employment |
| Ramadan hours | Annual government decisions (secondary source: [Roya News, Ramadan 2026 hours](https://en.royanews.tv/news/67616/Jordan-sets-official-working-hours-for-Ramadan-2026-across-sectors)) | Reduced hours announced each year; private-sector applicability must be checked against the official decision | Possible with a dated roster or schedule version | **Legal uncertainty**: I did not find the primary decision text |
| Flexible work | Flexible Work Regulation (secondary: [FES report](https://jordan.fes.de/fileadmin/user_upload/general/Jordan_Topics/Flexible_Work_Regulation_Report_-_En.pdf), [Al Tamimi](https://www.tamimi.com/law-update-articles/new-employment-regime-in-jordan-working-within-flexible-arrangements/)) | Part-time, flexible hours, compressed weeks | Flexible shift kind exists; core times ignored (Finding 3) | Verify the current regulation text in the Official Gazette |

**Architecture fit.** The separation is right in principle and I agree with it: Attendance produces facts and candidate minutes, Leave and Compensation own entitlements and rates, Payroll prices (ADR-0054, ADR-0065), and the policy carries `source: 'tenant' | 'country_pack'` so a Jordan pack can be added without changing the schema. Jordanian rules can be added without hard-coding them in the engine **once** these facts exist: weekly totals, minutes by day kind (working, rest, holiday), night minutes, a holiday calendar, and approved (not candidate) overtime linked to the worked days. Today they do not. I am not stating any legal rate beyond the 125% and 150% minimums the MoL text gives.

Separation of concerns as it should stand:
1. **Attendance facts:** punches, worked, breaks, expected, absence, day kind, night minutes.
2. **Approved payable hours:** approved days, approved overtime tied to attendance.
3. **Compensation rules:** 125% / 150%, exemptions, holiday calendar (country pack).
4. **Payroll money:** amounts, rounding, SSC and tax.

---

## F. Attendance-to-Payroll assessment

| Question | Answer | Evidence |
|---|---|---|
| Fields consumed | Only `unpaidMinutes` (as unpaid absence), `blockingExceptions`, `leaveState`, `inputsDigest`, `sequence`. Everything else is carried and unused | `deductions.ts:164-166`, `payroll-snapshot.ts:243-253` |
| Only approved attendance? | **No.** Freeze includes unapproved days; Payroll does not receive `daysUnapproved` | `snapshot.use-case.ts`, `PayrollAttendanceSource.attendanceOf` |
| Unapproved exceptions block payroll? | Blocking ones yes (`attendance_blocking_exceptions`). Warnings (late, unscheduled, invalid) no | `payroll-snapshot.ts:252` |
| Overtime candidate to payable | Never. Overtime is paid from Leave overtime claims with no link to attendance; a claim can exceed worked time | `payroll-period-sources.ts` comments; `payroll-overtime.ts` |
| Absence to deduction | **Not at all.** The deduction uses unpaid break minutes instead | C-2 |
| Paid/unpaid leave | Unpaid leave is taken from Leave **only if** there is no attendance snapshot | `deductions.ts` `unpaidQuantity` |
| Rest-day/holiday work distinguished? | Not in the snapshot. Only in overtime claims, via the working calendar that Finding 4 corrupts | H-3 |
| Same minutes paid twice? | Not by Attendance overtime (unused). A worker on approved full-day leave who also worked gets both (L-1). Unpaid break and absence are confused rather than double-counted | |
| Frozen snapshot immutable? | Snapshot rows are insert-only with sequences (good). The **days** behind them can be unlocked and changed (H-2), and the digest covers 8 days | H-2, H-3 |
| Reproduce the inputs of a past run? | Partly. Payroll stores snapshot id, sequence and digest. Day-level inputs are not in the snapshot, the digest is truncated, raw minutes are not stored, and locked days can change | |
| Corrections after finalization | Not handled: a new sequence is created; no correction run is triggered; open payroll defects N-1/N-2 from today's payroll audit (being fixed in work#144) apply | payroll audit report, work#144 |
| Tenant/employee boundaries | Application-level `tenant_id` filters on every query; unique event key is tenant-scoped; service grant limited to `attendance.read`. Integration isolation tests exist but need Postgres (not run). The idempotency collision H-5 is within a tenant, across employees | `time-event.repository.ts`, `attendance-isolation.integration.test.ts` |

**Conclusion:** Attendance does **not** give Payroll enough to pay correctly without inferring missing facts, and the one fact Payroll does use is the wrong one. Open PR work#144 (payroll pay-once and SSC) does not touch attendance or `deductions.ts` and changes none of these findings. work#143 (merged, the audited commit) only adds Overview screens.

---

## G. Test coverage assessment

**Executed:** 115 tests in 15 files, all passing (domain 48, application 67). Run from `/tmp/audit/ws` with Node 22.23.5 `--experimental-transform-types`, a module-resolution hook and a minimal vitest shim (no dependencies installed).

**Not executed:** `attendance-records.integration.test.ts`, `attendance-persistence.integration.test.ts`, `attendance-isolation.integration.test.ts` (need PostgreSQL and migrations, which the brief forbids); `apps/api` attendance and payroll specs (need NestJS and supertest, not installed); admin and mobile tests.

Weaknesses found:
- **Tests that assert defects:** `attendance-shifts.test.ts:70-103` asserts the overnight split.
- **Unrealistic inputs:** the offline test flushes within the 5-minute tolerance (`attendance-edge-cases.test.ts:147`); the test punch helper always sets the server clock equal to the punch time, so skew is never exercised by the scenario suites.
- **Isolated helpers:** `nearDuplicates` and `minutesFromMidnight` are tested or exist with no production caller.
- **No test** for: a scheduled no-show day; full-day leave on first calculation; recalculating an approved day; corrections on locked days; freeze with unapproved days; key collisions across employees; import of past punches; unscheduled employee time zone; Payroll's use of `unpaidMinutes`; core hours; schedule rest-day classification.
- **Assertions:** many tests check exception kinds and not the minute buckets; snapshot tests check sequence, not totals against independent arithmetic.

**Proposed test matrix** (no tests were added):

| Layer | Must cover |
|---|---|
| Unit (calculation) | every row of section D with exact minute buckets; Finding 2 sub-cases; flex with explicit core; rounding table including overtime rounding; raw vs rounded stored |
| Application (dispatcher + in-memory) | overnight attribution and HR correction across midnight; consecutive nights; split nights; offline upload next day; import of yesterday; device clock drift; no-show day creation; leave first calculation; approval → unchanged recalculation; correction on locked day; back-dated policy; key reuse across employees and kinds; unscheduled employee in Asia/Amman |
| Integration (PostgreSQL) | the same ingestion and pairing through real repositories and indexes; concurrent same-key race; tenant isolation; stale reconciliation query at volume |
| Cross-module | Attendance freeze → Payroll snapshot → deduction lines with hand-computed amounts; Leave working-days fallback with and without a policy; overtime claim vs attendance worked minutes |
| End to end | mobile offline queue → API → day → admin approval → freeze → payroll run → payslip, in Arabic and English |

---

## H. Correction roadmap (nothing implemented)

### 1. Critical calculation defects

| # | Problem | Correct expected behaviour | Affected | Tests | Depends on | Risk if not fixed |
|---|---|---|---|---|---|---|
| 1.1 | Overnight attribution (F1, C-4) | Attribute each event to the **shift instance** whose window (start − early allowance to end + late allowance) contains it; the attendance date is the shift's start date. Fall back to the civil date only when no shift instance claims the event. Recalculating a day reads events by the instant window, not the date column. Corrections use the same resolver. Handle two shift instances competing for a punch by nearest boundary, and keep cross-midnight breaks inside the instance | `ingest`, `time-event.repository.forDay`, `recalculate`, `correction`, `minutesFromMidnight` | consecutive nights, split night, overlapping instances, cross-midnight break, HR correction of a night, offline next-morning upload | none | Every night worker shows two absent days |
| 1.2 | Re-timing of late punches (C-1) | Trust `reportedAt` for `capturedOffline` and import/device sources within a configurable backlog window (for example 7 days); keep server time as evidence; compute date and instant from the **same** value; flag skew as an exception instead of silently moving the punch; add an impossible-duration guard (for example > 16 h) | `time-event.ts`, `ingest`, `transfer` | offline next day, import yesterday, drifting device, future-dated punch | 1.1 | Offline and device data pay huge overtime or full absence |
| 1.3 | No-show days (C-3) | Materialise expected days for each active employment (a daily job or on-demand for a period before freeze); absence must exist without punches | `ingest`, new day-generation job, `activeEmployments` | scheduled no-show, roster rest, leave day | 1.4 | Absence never recorded |
| 1.4 | Full-day leave first calculation (H-1) | Use the **current** expected minutes from the resolved expectation | `recalculate.leaveOverlayFor` | first calculation with leave | none | Leave days counted as absence |
| 1.5 | Break baseline (F2) | Default expected = span − unpaid break segments − split gaps; scheduled unpaid breaks deducted (or flagged) when not punched, by policy | `shift.ts`, `calculation.ts` | all Finding 2 sub-cases | none | 30 min false absence per day |

### 2. High-impact integration defects

| # | Problem | Correct behaviour | Affected | Tests | Depends | Risk |
|---|---|---|---|---|---|---|
| 2.1 | Payroll reads unpaid break minutes (C-2) | Deduct approved **absence** minutes (and unpaid leave from Leave, once, without double counting); never break minutes; set `scheduledMinutesInPeriod` from Attendance expected totals | `payroll/deductions.ts`, `AttendanceFacts`, `payroll-period-sources.ts` | hand-computed deduction amounts | 1.3, 1.4 | Wrong pay for every employee once attendance is frozen |
| 2.2 | Snapshot content (H-3) | Per-day lines, minutes by day kind (working, rest, holiday), night minutes, `daysUnapproved`; Payroll blocks if any day is unapproved | `snapshot.use-case`, Payroll blockers | freeze with unapproved days | 2.1 | Payroll pays unreviewed data |
| 2.3 | Overtime not linked to attendance | Approved overtime = claim checked against worked minutes beyond expected on that date | Leave claims, Attendance | claim exceeding worked time | 1.1 | Unworked overtime paid |
| 2.4 | Unscheduled = rest (F4) | Return `unscheduled` with no assignment; label schedule rest-day work as `rest_day_work` | `expectation-resolution.dayKindOf`, `calculation.presence` | Leave fallback, overtime day kind | none | Leave refused; overtime overpaid at rest-day rate |
| 2.5 | Freeze has no UI or scheduler; `attendance_snapshot_missing` unused | Decide per payroll group whether attendance is required; raise the blocker when it is | Payroll, admin | group with and without attendance | 2.1, 2.2 | Silent fallback |

### 3. Data integrity and historical reproducibility

| # | Problem | Correct behaviour | Affected | Tests | Risk |
|---|---|---|---|---|---|
| 3.1 | Recalculation reopens approved and locked days (H-2) | Unchanged digest leaves state alone; locked days refuse recalculation and corrections; changes after freeze go to an adjustment in the next period | `attendance-day.ts`, `recalculate`, `correction`, `publish-policy` | approve → recalc; correct locked day; back-dated policy | Paid history silently changes |
| 3.2 | Snapshot digest truncated | Full SHA-256 over every day digest | `snapshot.use-case.digestOf` | 31-day month change on day 20 | Undetected drift |
| 3.3 | Raw minutes not stored (F6) | Store raw worked, raw overtime, rounded values and the rounding rule; round overtime separately if the policy says so | `calculation`, `day-rows`, migration | rounding table | Disputes cannot be answered |
| 3.4 | Digest misses engine version and employment dates | Include them | `calculation.digestOf` | engine bump marks stale | Stale days not found |
| 3.5 | Event immutability by convention | Database trigger refusing update/delete on `attendance_time_event` | migration | direct SQL update refused | Silent tampering |
| 3.6 | Policies can overlap or be back-dated | Refuse overlapping published periods; refuse `effectiveFrom` earlier than the latest frozen period | `publish-policy` | overlap, back-date | Re-rates history |

### 4. Legal compliance support (country pack, not the engine)

Holiday calendar feeding expectations (official, religious, Ramadan hours); weekly 48 h and 11 h/day checks (Art. 56); Art. 57 annual 30-day / 10 h counter; exempt categories (Art. 58) from Employment; night-minute bucket and juvenile 20:00 to 06:00 check (Art. 75); weekly rest granted check (Art. 60). Dependencies: 1.1, 2.2. Risk: non-compliant overtime and holiday pay.

### 5. Reliability and security

- 5.1 Namespace idempotency keys by employment and kind on every path; include the source label in import keys (H-5).
- 5.2 Tenant zone from Organization settings instead of `'UTC'` (H-4); check employment start and end on the local date (M-5).
- 5.3 Scheduled stale-day reconciliation and automatic leave reconciliation (M-4).
- 5.4 Wire `nearDuplicates` and `duplicateWindowSeconds` as a `duplicate_punch` warning (F5), keeping both events.
- 5.5 Own-day checks on approve-day and waive-exception (M-9).

### 6. UI and usability

Correct exception labels (M-1); stop repeating `late_event_after_approval` (M-2); show no-show days in the dashboard; show raw and rounded minutes; distinguish candidate vs approved overtime and pending vs confirmed absence on the day screen; show stale or recalculation-required days clearly; add a freeze screen that lists unapproved days and blocking exceptions before freezing; implement explicit core times (F3).

---

## I. Final recommendation

**Do not connect attendance to production payroll yet.**

Before approval, these must be fixed and proven by end-to-end tests with hand-computed numbers:
1. Overnight attribution and cross-midnight corrections (1.1).
2. Offline, device and import punch timing (1.2).
3. No-show day materialisation (1.3) and full-day leave on first calculation (1.4).
4. Break baseline (1.5).
5. Payroll deducting absence and unpaid leave instead of break minutes (2.1), with a per-day, approved-only snapshot (2.2).
6. Locked and approved history protected from recalculation and correction (3.1), with a full snapshot digest (3.2).
7. Unscheduled employees and the tenant time zone (2.4, 5.2), and idempotency key namespacing (5.1).

Until then, keep payroll groups on Leave-based deductions only (the current de facto state) and do not call the freeze endpoint in any environment that runs payroll.

---

## J. Disagreements with the previous audit

- **Agree** with all six findings as real defects in the code.
- **Finding 1: stronger than stated.** It is not "may": it is proven end to end, it is codified by the repository's own end-to-end test, and HR cannot correct it.
- **Finding 2: agree, and add** the opposite asymmetry (an unpunched break is credited as work) and the multiple-break case. Absence and overtime do share one baseline; the baseline is the default that is wrong.
- **Finding 3: agree.** Severity Medium rather than Critical: it creates false lateness exceptions but does not change worked or absence minutes.
- **Finding 4: agree on the classification; disagree that the main risk is false absence.** No false absence results. The real impact is in Leave (requests refused) and overtime pricing (rest-day rate), which the previous audit did not mention.
- **Finding 5: agree.** I add the cross-employee key collision, which is a worse duplicate-handling problem than the missing near-duplicate warning.
- **Finding 6: agree.** Raw time is reproducible from immutable events today, so this is auditability (Medium), not a calculation error; but the documentation claims raw minutes are stored, which is false.
- **Not covered by the previous audit and more serious than most of its findings:** C-1 (late punches re-timed), C-2 (Payroll reads the wrong field), C-3 (no-show days never exist), H-1 to H-5.
- **Insufficient evidence:** database-level behaviour (indexes, isolation, concurrency) was verified by reading migrations and the in-memory unique-violation path only, not against PostgreSQL. Legal items marked "secondary source" need the Arabic Official Gazette text.

---

## 10. Final verification

1. **No source files modified:** `git status --porcelain` in `/home/claude/munaxa-work` printed nothing at the start and at the end.
2. **No files created or deleted in the repository.** All scratch work was in `/tmp/audit` (outside the repository). This report and the scenario scripts are in `/mnt/project-files/reports/2026-12-09-work-attendance-independent-audit/`, outside any repository.
3. **No database or external environment changed.** No database was started; stores were in memory. No AWS call. Testing stays off.
4. **No branch, commit or PR created.** HEAD stays at `c7a8b7bf8864b854221ccf015dc5103790c8647b` on `claude/project-thread-gy57dp` (identical to `origin/main`). `git fetch origin main` was the only git network call (read-only).
5. **Working tree status:** `On branch claude/project-thread-gy57dp — nothing to commit, working tree clean`.
6. **Tests executed:** 115 attendance unit and application tests in 15 files, all passed. About 80 independent scenario runs through the real dispatcher (`evidence-scripts/s1.ts` to `s7.ts`).
7. **Tests not executed:** 3 attendance PostgreSQL integration files, `apps/api` attendance and payroll specs, admin and mobile tests (no database, NestJS or Flutter toolchain; installing them was not allowed).
8. **Not accessed:** the Arabic Official Gazette text of the Labour Law and amendments; the primary 2026 Ramadan working-hours decision; the Flexible Work Regulation's official text (secondary sources cited).
