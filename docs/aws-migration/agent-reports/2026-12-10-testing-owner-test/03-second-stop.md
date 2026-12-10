# 03: Testing stopped again (10 Dec 2026, afternoon)

Owner 13:44 UTC (in the admin redesign thread): "i dont need the testing now".

| Step | Evidence | Result |
|---|---|---|
| Testing down | [run 48559611783](https://github.com/munaxa/munaxa-platform/actions/runs/48559611783) | Testing down success, Stop the database success |
| H-20 disarm | connector DeleteSchedule | P `...-p-20261210t1500`, S `...-s-20261210t1530` deleted |
| Nothing left running | ECS, ELB, RDS reads | 0 services, 0 tasks, 0 load balancers; `munaxa-nonprod-pg` stopped |

Session length about 2 hours 10 minutes (up ~11:35 to down ~13:50 UTC). Still open for the owner: payroll profiles
for EMP-2026-000003 and EMP-2026-000004.
