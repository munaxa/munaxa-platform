# Work attendance: fixes for the 9 Dec 2026 independent audit

- **Date:** 9 Dec 2026
- **Asked by:** Tamer. He asked for a read-only audit first (report in `audit/`), then picked **"Fix everything in the report"** on the decision card.
- **Code:** [munaxa-work#145](https://github.com/munaxa/munaxa-work/pull/145), branch `claude/project-thread-gy57dp`, based on main `216e782` (which already includes the payroll fixes in work#144).
- **Status:** **MERGED** as munaxa-work `9956472` after a clean security review (0 Critical, High or Medium) and green CI. Not deployed, and Testing stays off.

## Verdict

The audit's verdict was **not production-ready: do not connect attendance to payroll.** All 4 Critical defects and every High and earlier finding are now fixed and covered by tests. The audit's own scenario scripts were run again against the fixed code; the before and after output is in `scenario-output/`.

Payroll reads attendance only when a period is frozen, and a freeze now needs every day approved. Before attendance drives real pay, HR still has to run one supervised month (approve the days, freeze, compare against the payslips).

## What was fixed

| Audit item | Before | After |
|---|---|---|
| **C-1** Late uploads re-timed | An offline, import or manual punch more than 300 s late was moved to the time the server received it. An offline clock-out the next morning gave **1,440 worked minutes**, and importing yesterday gave **0** | Those sources keep the time the person punched, inside a backlog window (`offlineBacklogHours`, 168 h by default). Only a live device with a bad clock falls back to server time, and the day is flagged `clock_skew`. Anything older than the backlog is refused (`event_too_old`). The scenarios now give 540 and 540 |
| **C-2** Payroll deducted break minutes | `deductions.ts` used `unpaidMinutes`, which holds **unpaid break** minutes, as unpaid absence | The unpaid quantity is `absenceMinutes` plus unpaid Leave minutes. A period with unapproved days is blocked (`attendance_days_unapproved`) |
| **C-3** No-show days missing | A day existed only once somebody punched, so a scheduled no-show had no day, no absence and no deduction | `attendance.open-expected-days`, the new hourly housekeeping job (per company, machine context) and every freeze open each expected day and calculate it. The result is `absent_unexplained`, or `absence_pending_explanation` when Leave cannot answer |
| **C-4** Overnight shifts | A clock-out after midnight was filed on the next day: missing out on day D, a 1,440-minute early departure on D+1, and HR could not repair it | The closing punch belongs to the shift's start day. Corrections are dated by the correction's attendance date. Night 22:00 to 06:00 now gives 480 on day D and no D+1 day |
| F1 overnight (earlier finding) | Same as C-4 | Fixed with C-4 |
| F2 expected minutes include the unpaid break | 08:00 to 17:00 with a 30-minute unpaid break expected 540 | Expected is 510. Unpunched scheduled unpaid breaks are deducted (`deductUnpunchedBreaks`), and `missing_break_end` is raised |
| F3 core times ignored | A flexible shift raised late/early against the window start | Late and early are measured against `coreStartLocal` / `coreEndLocal`. Partial leave suppresses them |
| F4 unscheduled treated as rest | No schedule meant "rest", so Leave refused and overtime was priced as rest day | No schedule means `unscheduled`. `rest_day_work` and `holiday_work` are reported apart. Public holidays come from the Organization working calendar (grant `organization.calendar.read`) |
| F5 `nearDuplicates` unused | Not flagged | `duplicate_punch` is raised. So are too-long intervals and daily/weekly limits (Labour Law Art. 56-60 figures in the Jordan pack) |
| F6 raw minutes not stored | Only rounded figures were kept | `rawWorkedMinutes` and `nightMinutes` are stored. Overtime can follow its own rounding rule. The admin day page shows raw, night and unpaid-break minutes |
| Full-day leave on the first calculation | Counted as absence until a second recalculation | Applied on the first calculation. Working on a full-day leave is flagged (`worked_on_leave`) |
| Recalculation unfroze days | A recalculation un-approved approved days and unlocked frozen ones | An unchanged digest only clears the stale mark. A locked day refuses recalculation and corrections (`day_locked`) |
| Freeze allowed unapproved days | The digest covered only 8 days | A freeze needs every day approved (`days_not_approved`). The snapshot stores per-day lines and totals, with a full sha256 digest |
| `DEFAULT_ZONE` UTC | Hard-coded | The company zone is used everywhere (ingest, dashboard, self-service, roster) |
| Idempotency key not namespaced | The same key from two employees dropped the second punch | Keys are namespaced by employment and kind, or by source and scope (scenarios K1 and K2 are now false) |
| Others | | Nobody approves their own day or resolves their own exception. Policies cannot overlap or reach frozen days. A punch outside the employment is blocking and pays nothing. Time events are immutable in the database (trigger) |

**Correction to the audit (section "Tenant/employee boundaries"):** the audit described tenant isolation as application-level `tenant_id` filters only, because it could not run PostgreSQL. Checked against a local PostgreSQL 16 with all migrations: every `attendance_*` table (16 of them) has row-level security enabled **and forced**, and the 23 attendance integration tests, isolation included, pass. The new hourly job reads its tenant list through a SECURITY DEFINER function owned by a NOLOGIN role, following the existing pattern.

## Two more defects found while re-running the scenarios (fixed in the PR)

1. `open-expected-days` handed the recalculation a day version that the store did not hold, so the day stayed "pending" and the error was swallowed. It now recalculates the stored rows. A test was added (`expected-days.test.ts`).
2. A punch before the start date was flagged, but its minutes still counted as regular or overtime. Days outside the employment now give 0 payable minutes.

## Security review (first pass at f21450e: 0 Critical, 1 High, 1 Medium, 3 Low)

All fixed in `012a5a7` except L-3, which was accepted:

- **H-1.** An employee's own punch marked "offline" could carry any time up to 7 days back with no review. Payroll now deducts absence, so that was a way to change pay. Now a phone, browser or API punch is believed for 24 hours at most. Whenever its own time is used beyond the clock tolerance, the day gets a **blocking** `clock_skew` review showing how far off it was. Device and file imports are unchanged.
- **M-1.** An HR officer could enter or import punches for their own employment, which skipped the correction flow. These are now refused (`own_punch_after_the_fact`).
- **L-1.** The database trigger now freezes every column of a punch except bookkeeping. Location may only be erased.
- **L-2.** A correction's time must fall within its attendance day, from 12 hours before it starts to 12 hours after it ends.
- **L-3 (accepted).** A retry that straddles the deploy can store a punch twice, because the key format changed.

**Re-review at `5d60eac`:** H-1, M-1, L-1 and L-2 were verified fixed, and L-3 was accepted. That leaves 0 open Critical, High or Medium findings. Review report: [platform#408](https://github.com/munaxa/munaxa-platform/pull/408), folder `2026-12-09-work-attendance-audit-fixes-security-review/`.

CI fixes after the first push: 9 files were split to meet the line budgets, the new columns were mirrored in `prisma/schema.prisma` (migration drift check), and the calculation and policy types were moved into their own files to break import cycles.

## Remaining behaviour to know

- A correction that HR makes on an **approved but not yet frozen** day sends the day back to "calculated", and HR approves it again. Frozen days refuse corrections.
- Script `s2.ts` stops at its last block in both the before and after runs. That block calls the old `recalc` with no day, which is a harness limit. `s8.ts` covers those cases (S13 to S15) the way the product does now, through `open-expected-days`.
- Old script lines that freeze a month with only 1 of 3 days approved now get `days_not_approved`. That is the intended new behaviour. `s8.ts` S29 freezes with every day approved and shows that the frozen day refuses a correction.

## Tests

| Suite | Result |
|---|---|
| attendance | 158 passed (includes 23 PostgreSQL integration tests) |
| payroll | 144 passed |
| country packs | 143 passed |
| API attendance + payroll specs | 78 passed (PostgreSQL) |
| admin attendance / employment / payroll | 243 passed |

tsc and eslint are clean. The OpenAPI document was regenerated and the check passes.

## Deploy notes

- Images: API and admin.
- Migration: `20261209220000_attendance_audit_fixes`. It adds policy columns, day raw/night columns, exception kinds, snapshot totals plus `day_lines`, the immutability trigger, and the `work_attendance_housekeeper` role with `app_attendance_housekeeping_tenants()`.
- The hourly housekeeping starts with the API. Nothing else needs switching on.

## Files

- `audit/INDEPENDENT-ATTENDANCE-AUDIT.md`: the read-only audit, as delivered.
- `evidence-scripts/`: the scenario scripts. `s8.ts` is new and covers no-shows, full freeze, and joiner/leaver punches with a realistic clock. Run them with `node --experimental-transform-types --import ./register.mjs sN.ts` against a `git archive` copy at `/tmp/audit/ws`.
- `scenario-output/before/`: output at `c7a8b7b`. `scenario-output/after/`: output on this PR.
