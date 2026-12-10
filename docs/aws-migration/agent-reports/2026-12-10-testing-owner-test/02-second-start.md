# 02: Testing started again (10 Dec 2026, afternoon)

Owner 11:22 UTC: "Start the test".

| Step | Evidence | Result |
|---|---|---|
| Testing deploy (down) | [run 48534722906](https://github.com/munaxa/munaxa-platform/actions/runs/48534722906) | Work `9956472` -> `1db43f3` (work#146 employee/team websites, work#148 admin redesign step 1, work#147 owner-test fixes) |
| Nonprod apply | Not needed: only reports merged on platform main since the morning apply (#411) | - |
| H-20 arm | connector, gate checks all true | P `...-p-20261210t1500`, S `...-s-20261210t1530` (18:00 / 18:30 Amman) |
| Testing up | [run 48535256472](https://github.com/munaxa/munaxa-platform/actions/runs/48535256472) | Success |
| Migrations by hand | identity-migrate:24, work-migrate:26, control-migrate:8, docs-migrate:7, school-migrate:7 | All exit 0 (no new Work migrations since `9956472`) |
| Roles / Identity | Identity unchanged (`c720e59`) since the morning reseed and restart | Not needed |
| Testing deploy (up) | [run 48538803540](https://github.com/munaxa/munaxa-platform/actions/runs/48538803540) | Work `1db43f3` -> **`139f9bc`** (work#149: app photo, Undo, Rehire, Manage person) |
| Health | ELB target health | 11 of 11 healthy |

APK **1.0.28** (built from `139f9bc`): [munaxa-work-testing-1.0.28.apk](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-testing-1.0.28/munaxa-work-testing-1.0.28.apk).

Still open for the owner: payroll profiles for EMP-2026-000003 and EMP-2026-000004.
