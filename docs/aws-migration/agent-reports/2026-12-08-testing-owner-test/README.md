# 8 Dec 2026: Testing started for the owner's test (while payroll is still being built)

Owner request (Tamer, 8 Dec 08:57 UTC): "Can we start testing while you build the payroll?"
Answer: yes. Testing runs what is merged on main; payroll work not merged yet is not included.

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| AWS connector | Owner signed in again 09:00 UTC; `GetCallerIdentity` = root of 229251310592 | OK |
| Nonprod apply (website idle 1 hour, platform#377) | [run 48024649745](https://github.com/munaxa/munaxa-platform/actions/runs/48024649745), owner approved plan and apply | Plan matched declared intent exactly: 1 replace `module.identity[0].aws_ecs_task_definition.this`, nothing created or destroyed. Applied |
| H-20 arm | connector `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-08T15:00:00Z | ARMED: P `...-p-20261208t1500`, S `...-s-20261208t1530`; all 8 gate checks true |
| Testing deploy (before up) | [run 48025508656](https://github.com/munaxa/munaxa-platform/actions/runs/48025508656) | Work c125025 -> 4fc5ef4 (work#127 HR reports) |
| Testing up | [run 48025854942](https://github.com/munaxa/munaxa-platform/actions/runs/48025854942) | Green (its migrations job is skipped on dispatch, as before) |
| Migrations by hand | RunTask x5 (`*-migrate`, SGs `*-migrate`, public IP on) | docs, control, identity, school, work: all exit 0 |
| Testing deploy (after up) | [run 48027990119](https://github.com/munaxa/munaxa-platform/actions/runs/48027990119) | Work 4fc5ef4 -> 597a779 (work#128 payroll journal batch 1); work-migrate:19 exit 0 (migration 20261208100000) |
| Health | ELB target health | 11 of 11 target groups healthy (identity:22, work-api:22, work-admin:20, portals:5) |

Not needed this time: `seed-work-roles` and an Identity restart. No Work permission or role change since
7 Dec (identity main still e3bc16e), and Identity started fresh on the new task definition at up.

Android app: APK 1.0.18 ([run 47829043476](https://github.com/munaxa/munaxa-work/actions/runs/47829043476),
artifact expires 10 Dec 13:26 UTC) is still current: no mobile change after c125025.

## Notes

- The scheduled `down` at 06:28 UTC failed ("session plan changes more than the session") because the
  Identity task definition change was merged but not yet applied. Testing was already down and the
  database stop job succeeded, so nothing ran. The apply above clears it.
- Testing stops automatically at 15:00 UTC (18:00 Amman), with S at 15:30 UTC and the 21:00 UTC backstop.
- Logins: as in [2026-12-05-work-test-people](../2026-12-05-work-test-people/) (org munaxa-group).
