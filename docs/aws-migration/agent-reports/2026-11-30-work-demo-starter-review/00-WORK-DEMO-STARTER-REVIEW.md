# Independent review: Work demo starter data (munaxa-work#80)

- Date: 30 Nov 2026
- PR: https://github.com/munaxa/munaxa-work/pull/80, head `688e476` (base main `346ca8b`)
- Scope: tooling only (`tooling/testing-data/`, 12 files, +1,525 / -230). Read-only review: nothing pushed to the PR branch, no AWS call, nothing deployed.
- Owner request behind the PR (Tamer, 30 Nov 19:00 UTC): "For munaxa work, do as docs when you fill with starter data like demo data".

## Verdict

**No Critical and no High findings. 1 Medium, 5 Low.** The PR is safe to merge under the standing rule. The Medium (the demo data is pinned to dates in December 2026 and stops loading on a fresh tenant after 13 Dec 2026) should be fixed before the demo set is loaded into Testing if that load happens after 13 Dec.

## What was checked and how

| Area | Result | Evidence |
| --- | --- | --- |
| Tests | [V] 89/89 pass | `node --test "tooling/**/*.test.mjs"` on `688e476`, Node 22.23.5 |
| Synthetic dataset unchanged | [V] identical | Ran main's loader and the PR's loader against main's in-memory fake: dry run, run 1, run 2, both with default (30) and `--employees 30`. Same summaries (dry 216 planned / 39 unverifiable; run 1 255 created; run 2 0 created / 239 present), identical output lines, and all 285 write requests identical in method, path and JSON body. The only difference is one extra read, `GET /api/v1/compensation/plans` (the new one-dataset-per-tenant check). |
| Demo idempotency | [V] | Clean run 435 created; second run 0 created. |
| Resume after a crash | [V] | Injected a network failure after 1, 50, 200, 330 and 400 writes; each time the next run completed (434, 385, 235, 105, 35 created) and a third run created 0. Final record counts equal a clean run in every table (24 people, employments, contracts, profiles; 48 entitlements; 72 recurring pay lines; 23 reporting lines; 6 leave requests; 1 calendar, 4 holidays). |
| One dataset per tenant | [V] both directions | Demo on a synthetic tenant and synthetic on a demo tenant are both refused with `ConfigurationError` (exit 2) before any write, dry run included. |
| Target guard | [V] unchanged | `target-guard.mjs` is not touched; `loadConfig` still guards Work, API and Identity URLs before any dataset logic. `https://work.munaxa.com` and `https://work.munaxa.com.` refused with `--dataset demo` even with `--target-confirm`. A non-Munaxa host still needs an exact `--target-confirm` (pre-existing design). |
| Argument checks | [V] | `--dataset prod`, `--dataset` with no value, and `--dataset demo --employees 5` are all refused (exit 2 path). |
| 429 retry | [V] safe | The Work API's credentialed rate limit is a guard that runs before the handler (`apps/api/src/security/rate-limit.ts`) and sends `Retry-After`, so retrying a refused POST cannot double-write. Bounded: 5 retries, at most 65 s each. |
| Personal data | [V] none real | Invented common Jordanian names; every e-mail `@example.test`; invented birth dates; no national number, passport, IBAN or phone field; company and registration number (`DEMO-REG-0001`) fictional. |
| CI on `688e476` | Standards, Product isolation, Mobile green; Lint/Typecheck/Test/Build and Images still running at review time | GitHub check runs |

## Findings

### M-1 (Medium) The demo data is pinned to late 2026 and stops loading on a fresh tenant after 13 Dec 2026

The three annual leave requests start on 13, 20 and 27 Dec 2026. The annual policy sets no `maximumBackdateDays`, and Leave refuses a request whose first day is before today when that value is 0 (`packages/modules/leave/src/domain/eligibility.ts`, `backdated_beyond_policy`). From 14 Dec 2026 a demo load on a fresh tenant therefore stops with an error at the leave requests, after about 430 records are written; every later run stops at the same place. Two related effects: the employments are activated "now" (correctly, because of F-3), so a run in 2027 activates people after the default December 2026 payroll period and that period calculates 0 results; and the holidays and opening balances are for 2026 only.

Fix (small): derive the leave year, holidays year, request dates and default period from the run date (or a `--as-of` date), or at least move the annual requests into the future relative to today. Until then, load the demo set into Testing before 13 Dec 2026, or treat a failure at the leave requests as this known issue.

### L-1 (Low) A rejected or withdrawn demo request is raised again on the next run

`leaveRequestSteps` ignores requests in `withdrawn`, `cancelled` or `rejected` state when looking for an existing one. If a manager rejects one of the demo annual requests during a demo, the next loader run raises and submits a new one. Harmless for a demo, but it breaks "a second run creates nothing" after a user action. Consider matching any state.

### L-2 (Low) Working week reuse looks only at the first calendar

`calendarSteps` reuses `list[0]` of `/organization/calendars`. If a tenant keeps several calendars and the first is not `company-week`, the holidays are skipped even when a `company-week` calendar exists. Prefer finding by code first, then fall back to the first.

### L-3 (Low) The one-dataset-per-tenant check knows only the two dataset plans

The new guard refuses a tenant holding the other dataset's plan. A tenant-wide pay plan an administrator created in the admin screens would still make every salary `plan_assignment_ambiguous`. Relevant if the demo is loaded into a tenant someone has already set up by hand (for example the current Testing tenant). Consider refusing when any other tenant-wide plan exists.

### L-4 (Low, realism) Mid-year hires get a full year's balance

Hala Qasem (start 1 Mar 2026) and Zaid Masri (start 6 Sep 2026) get the full 14 annual and 14 sick days from their start date. A pro-rated balance would look more like a real company. Informational.

### L-5 (Low, cosmetic) Messages still say "synthetic loader"

The production-host refusal in `target-guard.mjs` reads "the synthetic loader never runs against it" also for `--dataset demo`. Wording only.

## Not findings

- The PR's own product findings F-1 (Compensation refuses `jo.*` treatment codes), F-2 (second payroll calculation answers 500) and F-3 (back-dated activation loses to the creation draft) are product issues outside this PR and were not re-verified here.
- The real end-to-end numbers in the PR body (435 created, rerun 0, 24 payslips) were not re-run in this review; the fake-API results above agree with them.

## Recommendation

Merge #80 (no Critical/High). Fix M-1 before loading the demo set into Testing if that happens after 13 Dec 2026; the Lows can follow in a later tooling PR.
