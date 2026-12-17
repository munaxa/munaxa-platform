# Security review: Work owner test fixes 17 Dec (munaxa-work#184)

- Date: 17 Dec 2026
- Reviewed: munaxa-work PR #184, branch `claude/project-thread-zislzp`, head `62221a3` (85 files, 31 owner fixes)
- Type: independent, read-only code review. The reviewer does not merge #184.
- Result: **0 Critical, 0 High, 0 Medium, 2 Low, 6 Info.** Findings sent to the builder thread.

## In plain words

The fixes are safe to merge from a security point of view. Two small points: changing a pay item's
tax or Social Security treatment leaves no record of what it was before, and the new "checked" tick
can also be set by the payroll approver and does not show who set it.

## What was checked

1. **"Checked" tick on pay run employees** (new table `payroll_result_check`, migration
   `20261217120000`, `PUT /payroll/results/:id/check`, `GET /payroll/runs/:id/checks`).
   Row-level security via `app_protect_table` (using + with check on tenant); unique per
   tenant + result; every query filters by tenant; result looked up through the tenant-scoped
   results store before a tick is written; table added to all three `PAYROLL_TABLES` fixtures.
   Both routes need `payroll.read-result`, which the salary rule (`salary-permissions.ts`) drops
   unless the person also holds the salary viewer role with two-step done. No pay figures stored.
2. **Change a pay item / plan** (`PATCH /compensation/components/:id`, `PATCH /compensation/plans/:id`).
   Needs `compensation.component.manage` / `compensation.plan.manage` (salary-bearing, two-step
   sensitive). Superseded items refused. Code, kind and calculation basis cannot change. Concurrency
   is safe: `updateRow` writes only `where version = expected` and throws a conflict otherwise.
   Finalized payroll lines are separate immutable rows, so past payslips do not change. The change
   is an in-place edit, not a new version (see L-1).
3. **Treatment code pattern** `^[a-z0-9]([a-z0-9._-]{0,62}[a-z0-9])?$`: checked in the DTO, the admin
   server action and the domain. Only lower-case letters, digits, dot, underscore, hyphen; must start
   and end with a letter or digit. No path to formula, HTML, SQL or bidi-character injection.
4. **Add an adjustment** form: posts the existing `POST /compensation/adjustments`
   (`compensation.adjust`, approval state from the plan as before); form shown only to holders of
   `compensation.adjust`; amount, reason (fixed list) and note length checked before sending.
5. **Approve / Reject claims from table rows**: the same `decideClaim` server action and
   `POST /leave/claims/:id/decision`; step, approver and separation-of-duties checks stay on the
   server; Next.js server actions keep the same-origin protection.
6. **Rest of the UI**: redirects after forms go through `safeReturnTo`; the new `run=` link on the
   payslip page is accepted only as a UUID; loan report notes are written to Excel as inline strings
   (never formulas); letter templates use `{{ salary.monthly }}`, still filled only with
   `letter.include-salary`; run page totals come from results already behind `payroll.read-result`.
   No new place shows a salary without the salary viewer role.

## Findings

| ID | Severity | Finding | Recommendation |
|----|----------|---------|----------------|
| L-1 | Low | Changing a published pay item edits its tax/SSC treatment, name and proration in place. Only `updated_by`/`updated_at` change; the old values are lost and no event or history row records the change. A treatment switch changes every later calculation. Plan rename follows the same pattern (name only). | Record who, when, old and new values (history entry, or show on Pay settings > History). |
| L-2 | Low (owner call) | The tick is written under a read permission, so payroll approvers and the HR administrator can tick too; taking a tick off deletes the row, so who removed it is lost; the page shows only the tick, not who or when. | Acceptable as a note for reviewers. Optional: show "checked by X at Y" on the tick. |
| I-1 | Info | Recalculation creates new result ids, so old ticks stop showing (changed pay looks unchecked, which is right) but their rows stay; no foreign key or clean-up. | None needed. |
| I-2 | Info | Ticks can still be set on finalized runs. | Harmless. |
| I-3 | Info | In `compensation-plan.ts` the new `rename()` sits under the "Retiring a version" doc comment. | Move the comment. |
| I-4 | Info | Treatment code pattern is safe (item 3). | None. |
| I-5 | Info | Work app clock map no longer draws its own OpenStreetMap credit, relying on the map snapshot to carry it. | Confirm on a phone (licence, not security). |
| I-6 | Info | Mobile CI check was failing when reviewed; other checks running. | Builder to get CI green before merge. |

## Status

Sent to the builder thread "Collect and fix Work issues from today's test". No Critical, High or
Medium open, so nothing here blocks merging #184 under the standing rule.
