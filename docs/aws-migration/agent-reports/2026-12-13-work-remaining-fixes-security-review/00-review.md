# Security review: Work "fix all the remaining" (munaxa-work#160, part 1)

Date: 13 Dec 2026. Reviewer: independent read-only review thread. Nothing merged or deployed by the reviewer.

Scope: munaxa-work PR #160, branch `claude/project-thread-hsufnz`, commits:

- `c58cd5e` Payroll pays only approved recurring pay (fixes pre-existing H-1 from
  [2026-12-13-work-bonus-reports-security-review](../2026-12-13-work-bonus-reports-security-review/)).
- `fa5c024` Admin Home: "Without a login" and "Without payroll profile" counts, pay date, pay changes this month.

Not in scope: two-step sign-in for the extra-permission roles (owner decided on 13 Dec that it is not required; L-3/L-4 of the extra-permissions review are owner-accepted).

Method: code reading of the changed files and the code they call (compensation write path, approval decisions, payroll period contract, Identity and Payroll repositories). Tests could not be run in the review container (private package registry needs a token the container may not use).

## Result in plain words

The main fix works: a salary change that is still waiting, or was refused, is no longer paid. The person keeps the pay that was approved before. One gap remains: if the approved pay had an end date (a temporary allowance), a waiting or refused change makes the old amount continue after that end date. The new Home counts show only yes/no counts and are properly protected; one count ("pay changes this month") can be silently too low in a big company.

## Findings

| ID | Rating | What | Status |
| --- | --- | --- | --- |
| M-1 | Medium | Waiting/refused change to a time-limited approved item pays the old amount after its approved end | Sent to builder |
| L-1 | Low | "Pay changes this month" counts only the first 200 pay records, only up to today, and includes waiting/refused changes | Sent to builder |
| I-1 | Info | `compensation.changed-since` keys on when a row was recorded, so a later approval is not listed; the period digest changes, so reconciliation still sees it | No action |
| I-2 | Info | Approving a change dated inside an already-finalized month pays no back pay (pre-existing, no arrears) | No action |
| I-3 | Info | "Has a login" counts a linked login whatever its membership status (a suspended login counts) | No action |
| I-4 | Info | The fallback reads one row per step (max 20) per waiting row; bounded | No action |

### M-1 Time-limited pay continues past its end

`payroll-query.ts` `payableRecurring` replaces a waiting/refused row with a copy of the last approved row it superseded, using the waiting row's dates (`withoutEnd`). But when a change is written, `writeAssignment` already closed the approved row at the change's start date, so the approved row's real end date is lost; and `amend-recurring` never carries an end date, so the change is open-ended.

Example: allowance 1,000 approved for 1 Jan to 1 Jul. HR records a change from 15 Jun. The approver refuses it. Payroll for December still pays 1,000.

Why it matters: someone with `compensation.manage` alone can extend a temporary allowance past its approved end by recording a change that is then refused. Before this PR the refused amount itself was paid, so this PR still reduces the risk.

Fix asked: keep the superseded row's original end on the new row when it is written (server-written mark), and cap the fallback copy at the earlier of the two ends. Also carry the end date into amendments (pre-existing: an approved amendment of a temporary item becomes open-ended). Add a test.

### L-1 "Pay changes this month" can be silently short

Home reads `effectiveThisMonth` from `compensation.dashboard`, which looks at only the first 200 recurring rows, counts up to today rather than the whole month, and includes waiting and refused changes. In a company with more than 200 pay records the number looks complete but is not. Fix asked: count over the whole tenant for the month (or hide the line when the page is full), approved/no-approval rows only.

## Checked and fine

- Waiting and refused rows never pay; a chain of several waiting changes falls back to the right approved row; a first salary still waiting pays nothing.
- No double pay: the closed approved row and the copy are next to each other, never overlapping. Rejecting a change does not reopen the old row.
- Payroll reads compensation only through this period contract (and the reconciliation digest uses the same filter), so overtime, leave payout and end-of-service see the same approved figures.
- Superseded rows are read with a tenant predicate and must belong to the same employment.
- `GET /identity/employments-with-login`: `identity.membership.read`, ids only, SQL tenant predicate (tested in PostgreSQL for another tenant), 200 cap, non-UUIDs dropped.
- `GET /payroll/statutory-profiles/{country}/coverage`: `payroll.read-result`, ids only (test asserts no profile facts), tenant predicate, 200 cap, invalid country answers empty.
- Home asks each read only when the person holds the permission, and hides a count when any batch fails. No salary amounts are shown.
