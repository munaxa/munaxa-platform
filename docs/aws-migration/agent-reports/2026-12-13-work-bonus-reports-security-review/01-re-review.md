# Re-review: munaxa-work#158 fixes at `b1054c6`

- Date: 13 Dec 2026
- Reviewed: `6f3a26a..b1054c6` ("Bonus security review fixes: approval kept for life, bonus treatments always wait, no double send")
- First review: [00-review.md](00-review.md)

## Result: M-1, L-1, L-2 fixed. 0 open Critical/High/Medium in the PR.

| Finding | Status | Evidence |
| --- | --- | --- |
| M-1 reversal leaves a bonus payable | **Fixed** | On record, the server writes the metadata mark `approval-asked: 'true'` when approval was asked. `withApprovalMark` strips any caller-supplied value first, so the caller cannot set or clear it. Metadata is written once (the one-time `update` writes the approval state; the row's metadata is read back unchanged). `subjectOf` now uses `approvalAsked(record) \|\| state === 'pending'`, so such an item needs at least 1 approval for its whole life. Approve then reverse gives `pending`, and so does reject then reverse; neither is paid (new tests in `compensation-bonus.test.ts`). Older pending items without the mark keep the previous rule. |
| L-1 `needsApproval` chosen by the caller | **Fixed** | Components with treatment `jo.variable_bonus` or `jo.annual_grant` always start `pending`, whatever the caller sends. Residual (Info): a bonus paid under some other one-time treatment on a no-approval plan still follows the plan. The admin bonus page always asks for approval. |
| L-2 second send after a partial failure | **Fixed** | A partly failed send returns to the same preview with `batch=<same id>` (UUID-checked), so a second Send reuses the same `sourceId` values and records only the people still missing. |
| L-3 assets report request count | Open (accepted by builder) | Unchanged. |
| I-1 to I-4 | Open (Info) | Unchanged. |
| H-1 pending/rejected salary changes paid (pre-existing) | Open | Builder plans its own PR. |

## New change in this commit: treatment codes

`compensation-component.ts` now accepts a payroll treatment code in the country pack spelling (`^[a-z0-9]([a-z0-9._-]{0,62}[a-z0-9])?$`, for example `jo.variable_bonus`). Before, the tenant-code shape refused dots and underscores, so the admin could not define a bonus item (nor #154's allowance). The value is a lookup string that Payroll matches. It is not used in SQL text, a path or a file name, so the looser shape adds no injection risk. **Info (I-5):** anybody allowed to define pay items can now choose any country-pack treatment, including ones Payroll treats as outside tax or Social Security (for example `jo.expense_reimbursement`). This is the intended set-up power and the company's own payroll decision. Worth keeping in mind for the audit log and the accountant check.

## Not checked

- Unit tests were not run by the reviewer (no dependencies installed here). The CI test job on `b1054c6` was still running at review time, and the other jobs (Standards, Product isolation, Mobile) passed.
- Reviewer does not merge work#158.
