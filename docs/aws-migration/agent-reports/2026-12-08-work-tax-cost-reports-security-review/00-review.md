# Security review: Work tax lists and payroll cost reports (munaxa-work#129)

- Date: 8 December 2026
- Reviewer: independent review thread "Review payroll journal security" (read-only; does not merge work#129)
- Target: [munaxa-work#129](https://github.com/munaxa/munaxa-work/pull/129) at `d7f97ad`, batch 2 of the payroll accountant/legal items: three admin Excel reports (income tax withheld per run, income tax for the year, payroll cost by department), ADR-0091. Admin only, no API or schema change.
- Method: static reading of the diff and the code it calls (`sources.ts`, `cells.ts`, `pay-reports.ts`, report catalogue and request parsing, salary rule, API rate limiter). Tests not run here.

## Verdict

**0 Critical, 0 High, 0 Medium, 2 Low, 3 Info.** Lows handed to the building thread ("Check what payroll still needs in Work").

## What holds

| Area | Result |
|---|---|
| Who can download | All three reports need `payroll.export` in the admin, and every API read behind them (`/payroll/runs`, `/payroll/periods`, `/payroll/runs/:id/results`, `/payroll/results/:id/deductions`) runs with the reader's own session and needs salary-bearing payroll rights, so the salary viewer role is required (ADR-0088). Nothing reads with a service grant. |
| Identifiers | Person columns are employee number, name and department only (`personCells`). No national ID or SSC number in any of the three files, as ADR-0091 says. |
| Reversed and unfinished runs | Yearly and cost reports count only runs with status `finalized` whose period ends inside the chosen dates; reversed, draft, calculated and approved runs are left out. The per-run tax list shows the run's status and a "not final" note like the existing per-run reports. |
| Bounded reads | Date range at most 366 days (catalogue `maxDays`), run id must be an identifier, list reads use the existing `allPages` ceilings and set the cut note. |
| File safety | Department, names and month headers are written as plain inline strings by the existing writer; no formulas. Sec-Fetch-Site guard from the #127 review still applies. |

## Findings

### L-1 (Low) Mixed currencies added together; pay months double-counted

A payroll result is one row per (run, employment, currency). `withheldByEmployee` (tax lists) and `costCells` (cost report) add gross, SSC and tax across currencies and format all sums with the first result's exponent, and `months` adds 1 per result, so a person with a foreign-currency allowance, or two finalized runs in one period, shows two pay months. For a list the accountant copies into the tax department's system, that is a wrong figure rather than a leak.

Fix suggested: keep currencies apart (per-currency sheet or column, or flag non-base currency) and count distinct months per person.

### L-2 (Low) Yearly reports can exceed the reader's API rate limit

The yearly tax list and the cost report make one `/payroll/results/:id/deductions` call per result per run (6 at a time). The API allows each person `RATE_LIMIT_USER_PER_MINUTE` = 1,000 calls by default, so a year for roughly 80 or more employees reaches 429. `must` then throws, the download fails, and the reader's own admin session stays rate-limited for the rest of that minute. Availability for an authorised user only; other sites cannot trigger it (Sec-Fetch-Site guard).

Fix suggested: read a run's deductions in one paged call (bulk read), or pace under the limit and mark the file cut instead of failing.

### Info

- I-1 Department is the person's department on the last chosen day, not at pay time (the file says so).
- I-2 The cut flag covers list reads but not the per-result deduction reads, which throw instead.
- I-3 The yearly reads are heavy by design; ADR-0091 bounds them to one year.
