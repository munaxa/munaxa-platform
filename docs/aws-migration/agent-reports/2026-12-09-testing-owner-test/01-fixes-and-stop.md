# 01: Fix during the test, owner fix list, Testing stopped (9 Dec 2026)

## Fixed during the test [V]

- Announcements page read-only for admin.tamer, and employees could not read announcements. Not a rights
  problem: admin.tamer holds all 8 Work test roles (read-only Identity DB check). work-api logs showed
  `GET /api/v1/announcements` and `/api/v1/me/announcements` answering **402**: `announcements` (and `loans`)
  were missing from the Work licence catalogue (`unlisted.*`). Fixed in
  [munaxa-work#141](https://github.com/munaxa/munaxa-work/pull/141) (merged `d47e4db`): announcements are core,
  loans come with payroll. Deployed by Testing deploy run 48286547304.
- Payroll "Calculate payroll" 500: duplicate key `payroll_run_active_idx` (a run for 2027-01 already awaits
  approval). Put on the fix list.
- Payroll approve `self_approval_not_permitted`: by design (the person who calculated cannot approve).

## Owner fix list

18 items with the owner's decisions (missed-punch alerts, bell for every user, announcements in both languages,
company's own employee number, HR corrects punches directly and only HR, Documents/Letters/Assets add screens,
reports per employee, and fixes). Handed to thread "Fix Work issues from today's test".

## Testing stopped [V]

Owner 13:21 UTC: "Stop the test and start fixing all".

| Step | Evidence | Result |
|---|---|---|
| Testing down | [run 48311344276](https://github.com/munaxa/munaxa-platform/actions/runs/48311344276) | Testing down success, Stop the database success |
| H-20 disarm | connector DeleteSchedule | P `...-p-20261209t1500`, S `...-s-20261209t1530` deleted |
| Nothing left running | ECS, ELB, RDS reads | 0 services, 0 tasks, 0 load balancers; `munaxa-nonprod-pg` stopped |

Session length about 4 hours (up ~09:20 to down ~13:25 UTC).
