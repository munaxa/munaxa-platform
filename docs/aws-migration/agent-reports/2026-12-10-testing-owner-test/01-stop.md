# 01: Testing stopped (10 Dec 2026)

Owner 09:29 UTC: "You can stop the testing for now" (moving on to the admin website redesign, handled in its own thread).

| Step | Evidence | Result |
|---|---|---|
| Testing down | [run 48515085475](https://github.com/munaxa/munaxa-platform/actions/runs/48515085475) | Testing down success, Stop the database success |
| H-20 disarm | connector DeleteSchedule | P `...-p-20261210t1215`, S `...-s-20261210t1245` deleted |
| Nothing left running | ECS, ELB, RDS reads | 0 services, 0 tasks, 0 load balancers; `munaxa-nonprod-pg` stopped |

Session length about 3 hours (up ~06:35 to down ~09:35 UTC). No owner fix list was sent in this thread during the test.
Open for the owner: payroll profiles for EMP-2026-000003 and EMP-2026-000004 (see README).
