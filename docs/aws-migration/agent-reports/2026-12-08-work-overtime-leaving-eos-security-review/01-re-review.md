# Re-review: munaxa-work#130 at `0dad970` and `eabfff3`

- Date: 8 December 2026

## Result: 0 Critical, 0 High, 0 Medium, 0 Low open

| Finding | Status | Evidence |
|---|---|---|
| L-1 overtime approved after its month is finalized is never paid | **Fixed** in `0dad970` | Leave publishes approved claims worked in the 12 months before the period up to its end (`monthsBefore`); at capture Payroll drops claim ids already on a `country_rule` earning line of a finalized, unreversed run (`paidClaimIds`, tenant-joined parameterised SQL), so a late claim is paid once in the next run with review warning `overtime_paid_late`. Test `payroll-overtime-paid.test.ts`. |
| N-1 (new Low, from the L-1 fix) first run after release re-pays up to 12 months of overtime HR already paid by hand | **Fixed** in `eabfff3` | `payroll_group.overtime_paid_from date not null default current_date` (existing groups: migration day; new groups: creation day; never written by the app). Capture drops claims whose work date is before it. |
| N-2 (new Low, from the L-1 fix) two runs calculated before either is finalized both carry a late claim | **Fixed** in `eabfff3` | Finalize calls `claimsPaidElsewhere` inside the finalize transaction before any output is written. It takes `pg_advisory_xact_lock(hashtext('payroll-finalize:<tenant>'))`, so finalizations of one tenant are serialized; under the default READ COMMITTED isolation the second finalizer's next statement sees the first one's committed lines. Any claim id on this run's lines that is on another finalized, unreversed run of the same employment refuses finalize with `overtime_already_paid`. Tests plus the Postgres API spec. |

## Info added

- I-5 A claim for work done before `overtime_paid_from` but approved after it is not paid by payroll; HR pays it by hand, as before this release. ADR-0092 addendum says so.
- I-6 `current_date` is the database server's date (UTC on RDS), so a group created just after midnight Amman time gets the previous UTC day. Harmless.
- I-7 The paid-claims reads scan each employment's `country_rule` earning lines over all time; fine at current size, a date bound can be added later.

Info I-1 to I-4 from [00](00-review.md) stay as recorded. Merge of work#130 is for the building thread once its CI is green; the reviewer does not merge it.
