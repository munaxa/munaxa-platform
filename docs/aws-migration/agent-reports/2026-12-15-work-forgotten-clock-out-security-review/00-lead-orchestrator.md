# Work: forgotten clock-out fix, independent security and correctness review

- **Date:** 15 Dec 2026
- **Reviewed:** munaxa-work#171 "Work app: a forgotten clock-out no longer counts into the next day", head `2169598` (branch `claude/project-thread-bltmfo`)
- **Kind:** read-only review. No code pushed, nothing deployed, Testing unchanged. The builder thread merges work#171.
- **Owner rule (Tamer, 15 Dec 2026):** "It should only set a duration when there is start and stop."

## Result

**0 Critical, 0 High, 1 Medium, 0 Low, 3 Info. After re-review at `4f100a0` ([01](01-re-review-4f100a0.md)): M-1 fixed, 0 open Critical/High/Medium.**

The fix is safe to merge from a security point of view. The Medium is a correctness gap against the owner's rule, on the exact data the owner reported; it was sent to the builder thread.

## What the PR changes

- API `attendance.my-attendance`: new optional `openSince` / `openDate` (new `own-open-stretch.ts`): the clock-in that a clock-out made now would still close, using the same `attributedDate` rule that dates punches.
- Mobile app: "at work", "on a break", the suggested punch and the Working row use `openSince`; no running hours on an open day; a day without a clock-out shows `09:41 – …` with no duration; Home "Worked today" counts only today's closed stretches.
- Employee website (/me): today's worked time counts closed stretches only (no `nowMs`).
- No migration, no new permission.

## Checks

| Check | Result |
| --- | --- |
| Cross-employee or cross-tenant exposure | **Pass [V].** `own` comes from `ownEmployment()` (the sign-in), not from the request; the query is still behind `AttendancePermissions.readOwn`; events are re-filtered by `employmentId === own` inside the tenant-scoped transaction. `attributedDate` only returns a date. |
| New fields leak nothing | **Pass [V].** `openSince` is the employee's own clock-in time, already present in `recentPunches`; `openDate` is a date. No ids, no HR data. |
| Overnight shifts (work#145 C-4/F1) | **Pass [V].** Same `attributedDate` and the same policy date as ingest (`policyFor(civilDateAt(now))`; own punches use server time since work#151). A shift through midnight stays open the morning after, and stops being open past the policy's longest interval (default 16 h). Covered by the new server test and app tests. |
| Owner's case (Mon 09:41 in, never out; Tue 17:00:40 out, 17:00:52 in) | **Pass on Tuesday [V]:** Monday is not open, Tuesday row shows `17:00 – …` Working, no 31 h. **Gap from Wednesday:** see M-1. |
| Week total, late, missing counts | Week total sums the server's `workedMinutes` (closed pairs only): pass. Late unchanged. Missing count: see M-1. |
| Old server without `openSince` | Pass: app falls back to today's punches only. |

## Findings

### M-1 Medium: a day that ends on an open clock-in can still show a duration and is not counted as missing

The app's day row shows `first in – last out · duration` whenever `lastOut` is set, and `_isMissing` is `(firstIn == null) != (lastOut == null)`. The server takes `firstIn` (first clock-in) and `lastOut` (last clock-out) independently (`domain/pairing.ts`). So:

- The owner's Tuesday (clock-out 17:00:40, then clock-in 17:00:52, never closed): from Wednesday on, the row reads `17:00 – 17:00 · 0 min` with an On time / Late pill, and the week's Missing figure leaves it out.
- In 08:00, out 12:00, in 13:00 forgotten: `08:00 – 12:00 · 4 h`, not missing.

This does not fully meet "only a duration when there is a start and a stop". Not a security issue.

**Suggested fix:** treat a day listed in the view's `missedPunches` (open `missing_clock_out` / `missing_clock_in` exceptions) as missing: no duration, Missing pill, counted in the week figure; at least require `lastOut` after `firstIn` before showing a duration.

### Info

- **I-1** Night worker: Home "Worked today" and the website's Today count only punches dated today, so a shift through midnight shows on yesterday's row. Consistent with how the server dates punches.
- **I-2** `my-attendance` now does about 3-4 more reads per call (policy, expectation, two day reads). Fine at this size.
- **I-3** A clock-in forgotten in the morning (for example 10:00) stays "open" until 16 h later (02:00), and a clock-out in that window closes it. This is the existing work#145 attribution rule, not new.

## Tests

Builder reports attendance module 155 passed (new `own-open-stretch.test.ts`, 3 cases), `flutter test` 144 passed, standards check clean. CI on `2169598` was still running at review time (Product isolation and Standards passed).
