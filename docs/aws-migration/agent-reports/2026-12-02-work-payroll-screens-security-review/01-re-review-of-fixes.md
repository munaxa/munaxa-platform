# Re-review of fixes: munaxa-work#98 commit 03a4762

- Date: 2 December 2026
- Reviewed: `e4085a3..03a4762` on `claude/project-thread-7jujhl` (16 files), read-only.
- Author's checks (reported, not re-run here): compensation 91 unit and 33 integration tests,
  admin 919 tests, typecheck, lint and standards pass; the new index tested on local Postgres.

## Result

**H-1, M-1, M-2 and L-4 fixed and verified by reading the code. 0 Critical, 0 High, 0 Medium
remain.** L-1, L-2, L-3, L-5 left as follow-ups, as agreed. One new Low (N-1).

| ID | Status | Evidence |
|----|--------|----------|
| H-1 | Fixed | `decision.use-case.ts` `whyNotDecidable()` refuses `already_decided_by_you` when a standing (not reversed) decision by `currentActor()` exists. Migration `20261202120000_compensation_one_decision_per_approver` adds a partial unique index on `(tenant_id, subject_kind, subject_id, decided_by)` where `reverses_decision_id is null and deleted_at is null`, which also closes the read-then-insert race. Test: two-approval plan, same approver twice refused, second approver approves. |
| M-1 | Fixed | Same helper refuses `decision_not_pending` unless `stateFromChain(existing, approvalsRequired) === 'pending'`, so approved, rejected and not-required changes cannot be decided again; changing them now needs the reversal path with its effective-date rule. Admin comment corrected. |
| M-2 | Fixed | `apps/admin/src/payroll/currency.ts`: exponent comes from `exponentOf(currencyCode)` on the server, the code must be three capital letters, and the amount must match `^\d{1,12}(\.\d{1,exp})?$` before any `BigInt`. The hidden `currencyExponent` field is gone and no longer read. Worst case is now 10^12 times 10^3, instant. |
| L-4 | Fixed | `deductionSource` must be one of `DEDUCTION_SOURCES` (the four the form shows), else refused before the API. |

## New Low

**N-1 Low: an approver whose decision was reversed cannot decide that change again, and the
refusal comes from the database.** The application check ignores reversed decisions, but the new
index still counts the original row (it has `reverses_decision_id is null`). So: A approves, the
approval is reversed while the change is future-dated, the change is pending again, A approves
again; the application lets it through and the insert fails on the index. No repository maps that
unique violation, so the person likely sees a general error rather than a clear message. Safe
(it refuses, never allows), just unclear. Options: also exclude rows that have been reversed from
the application check to match (refuse the same way in words), or map the index violation to
`already_decided_by_you`. The migration comment saying an operator can settle a duplicate "by
reversing one of them first" is also not accurate for the same reason (only deleting one would).
Not blocking.

## Conclusion

No Critical, High or Medium findings remain in munaxa-work#98 for the reviewed scope. Nothing was
deployed and Testing was not touched.
