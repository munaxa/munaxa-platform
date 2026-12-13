# Security review: Work "Add a bonus" and nine new Excel reports (munaxa-work#158)

- Date: 13 Dec 2026
- PR: https://github.com/munaxa/munaxa-work/pull/158 (branch `claude/project-thread-hsufnz`)
- Reviewed head: `6f3a26a` (parts 3 and 4 of the 13 Dec owner fix list: commits `84a9eea` reports, `6f3a26a` bonus)
- Reviewer: independent review thread. Read-only. Nothing deployed (Testing is off); the reviewer does not merge work#158.

## Result

| Severity | In this PR | Existed before |
| --- | --- | --- |
| Critical | 0 | 0 |
| High | 0 | 1 (H-1, the builder's open question) |
| Medium | 1 (M-1) | 0 |
| Low | 3 | 0 |
| Info | 4 | 0 |

**Merge advice:** fix M-1 first (small change in `decision-subject.ts` plus two tests). The Lows can follow. H-1 is older than this PR and needs its own change.

## What was checked and holds

- **Who may add a bonus.** The server action `sendBonus` checks `compensation.manage` again before it sends anything, and the API command `compensation.record-one-time` requires the same permission. `compensation.manage` is salary-bearing, so the salary rule (ADR-0088) removes it from anybody without the salary viewer role.
- **Second person.** Approving needs `compensation.approve`. Self-approval is refused in the domain (`self_approval_refused`) and by the database check `decided_by <> requested_by`, for reversals too, because `requestedBy` is copied onto every decision row.
- **Amounts come from the server.** The preview and the Send both recompute every amount from the salaries Compensation publishes (only `approved` and `not_required` records count), in exact minor units, rounded half up. Nothing from the browser is trusted except the request inputs (scope, mode, multiple, basis, date, pay item), which are validated (UUIDs, date shape, multiple 0.01 to 24.00).
- **Double Send.** Each person's item carries `sourceId = bonus-<batch>-<employmentId>`. The use case reads `(source 'manual', sourceId, component, employment)` first and a unique index backs it under concurrency, so pressing Send twice on one preview records once.
- **Payroll pays only approved one-time items.** `readPayrollPeriodHandler` now drops `pending` and `rejected` one-time items and gives one-time items their own component's treatment code (before, it was blank and pending items were paid).
- **Tenant isolation.** Every repository read used here filters on `tenant_id` (one-time by id, by source, payable within a period; decisions by subject). The bonus page builds its list of people from the tenant's own workforce read.
- **Salary data in the reports.** Salary register needs `compensation.export`; leave liability, end-of-service liability and loans owed need `payroll.export`. Both are salary-bearing, so they are removed without the salary viewer role, and every report reads the API as the signed-in person, so the API's own checks apply on top. Absence, overtime and missed punches carry hours only, no money. Birthdays shows dates of birth only where the person's file returns them (sensitive-field read), otherwise a note says some were withheld. Assets held keeps the per-asset Assets permission checks.
- **File safety.** The xlsx writer writes inline strings only (no formulas), so free text from notes and reasons cannot become a formula. The report route still refuses cross-site and same-site requests (`Sec-Fetch-Site`) and sends `no-store`.

## Findings in this PR

### M-1 Withdrawing a bonus approval does not stop the bonus (Medium)

`packages/modules/compensation/src/application/decision-subject.ts`, `atLeastOneWhenWaiting` raises `approvalsRequired` to 1 only while the item's stored `approvalState` is `pending`. On a plan that needs no approval (`approvalsRequired` 0):

1. Approver approves: state becomes `approved`.
2. Somebody reverses that approval before the pay date (allowed while `payableOn` is in the future). `subjectOf` now returns `approvalsRequired` 0, so `stateFromChain(chain, 0)` returns `not_required`, and `applyState` writes `not_required`. Payroll pays `not_required` items. The reversal looks like it worked but the bonus is still paid.
3. The same happens when a rejection is reversed: the bonus becomes `not_required` and is paid with no approval counted.

The owner's rule is that every bonus is approved by a second person before payroll pays it, and a reversal is the only way to withdraw one before the pay date, so this breaks the control the feature adds.

Fix: remember that the item asked for approval for its whole life (for example a `needs_approval` column on the one-time row, set from `needsApproval`), and use at least 1 whenever it is set, whatever the current state. Tests: approve then reverse gives `pending`; reject then reverse gives `pending`.

### L-1 "Needs approval" is chosen by the caller (Low)

`needsApproval` is an optional request field. On a plan that needs no approval, anybody holding `compensation.manage` can call `POST /api/v1/compensation/one-time` without it and the bonus is paid with no second person. The admin screens are safe (the bonus page always sends `needsApproval: true`, and the plan the admin set-up creates requires one approval), so this needs a direct API call by an insider who already records pay. Suggested: force `pending` on the server for bonus pay items (treatment `jo.variable_bonus`, `jo.annual_grant`) or for `reasonCode` `bonus`.

### L-2 Sending again after a partial failure can record a second bonus (Low)

`apps/admin/src/app/compensation/bonus/page.tsx` makes a new batch id (`randomUUID()`) every time the preview is shown. When some items fail, `sendBonus` sends HR back to the form; pressing Preview and Send again uses a new batch, so people whose bonus already went through get a second pending one. The approver would see two and can reject one, so nothing is paid twice without a second person missing it. Suggested: keep the batch in the back link, or warn when the person already has a bonus with the same pay item and pay date.

### L-3 Assets held report can use up the reader's API limit (Low)

`apps/admin/src/reports/people-more-reports.ts` reads the inventory (up to 20 pages of 100) and then one custody call per asset, 8 at a time. A company with more than about 1,000 assets reaches the per-user limit of 1,000 requests a minute in one download, and the reader's other screens are refused for the rest of that minute. Same kind as the 8 Dec tax report finding. Suggested: a bulk "current custody" read in Assets, or a lower cap with a "cut" note.

## Info

- **I-1** The bonus currency is taken from the first recurring record of the whole company (`recurring.items[0]`), not the person's own. A person paid in another currency would get a bonus in the wrong unit. Not reachable for a single-currency company.
- **I-2** A bonus approved after its pay month's payroll is finalized is never picked up by a later run (`payableWithin` the period only). Not a double pay; HR would have to record it again with a new date.
- **I-3** End-of-service liability reads the SSC category for the first 500 people only, with no note when more were left out.
- **I-4** Several report rows fall back to the employment UUID when the person is not in the workforce read (cosmetic, same family as owner item 6).

## Existed before this PR (the builder's open question)

### H-1 A pending or rejected salary change is paid (High, pre-existing)

`payroll-query.ts` reads every recurring row that overlaps the period (`overlappingPeriod`, no approval filter). Amending a salary closes the old period at the moment the change is written (`closePeriod` in `recurring-writer.ts`), before anybody approves it. So:

- a raise waiting for approval is paid from its effective date, and
- a raise the approver **rejected** is still paid, because the rejected row still overlaps the period.

The plan the admin set-up creates requires one approval for every pay change, so the second-person check on salary changes is not enforced where money is paid. The payroll run's own approval is a partial safety net only (the approver sees totals, not which lines are unapproved).

Filtering pending rows alone is not enough: the old row is already closed, so the person would drop to zero pay. The fix needs either the old period kept open until the new one is approved (and closed on approval), or the period read falling back to the superseded row while a change is pending or rejected. Recommended as its own PR, with a payroll test for each state.

## Not checked

- CI on `6f3a26a` was still running when reviewed.
- Nothing was run in Testing (off). Unit tests were not re-run by the reviewer.
