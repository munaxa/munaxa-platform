# 17 Dec 2026: Testing started for the owner's Work-only test

Owner request (Tamer, 17 Dec 08:28 UTC, 11:28 Amman): "Start test for work only".

Reading taken: bring up Work and what Work needs to run (Identity sign-in, Control, database, shared
edge); Docs and School off. Work needs Control (work-api carries `CONTROL_PLANE_TOKEN` and accepts the
`munaxa-control` audience), so Control stays on.

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| Changes since the 16 Dec stop | Work `ae0688f`: work#179, #180, #181 (app home/leave/attendance + server part), #182 (payroll finalize with tax/SSC, 8-hour day, usual leave types for existing staff), #183 (image build fix). Identity `19635bc` (identity#83 image fix). Control `f32c5d7` (control#30 image fix). School `2229eb0` (school#64). | No new database migration file and no role catalogue change in Work; no infrastructure change in platform. So no owner Approve, no roles reseed, no Identity restart beyond the normal image roll |
| Testing deploy | Dispatched [run 50010745307](https://github.com/munaxa/munaxa-platform/actions/runs/50010745307) | Success. Pins: identity a8e5c29 -> 19635bc, control 0aec28d -> f32c5d7, work a441e50 -> ae0688f, school 2710400 -> 2229eb0, docs stays cd02199 |
| AWS connector | Signed out at start; owner signed in again 09:18 UTC | OK (root, account 229251310592) |
| H-20 arm | connector `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-17T14:00:00Z | ARMED: P `munaxa-nonprod-session-cleanup-p-20261217t1400`, S `...-s-20261217t1430`; all 8 gate checks true |
| Testing up | [run 50019166940](https://github.com/munaxa/munaxa-platform/actions/runs/50019166940) (hard_stop_utc 14:00) | Success (its migrations job is skipped on dispatch, as before) |
| Docs and School off | ECS UpdateService desiredCount 0 for docs-api, docs-web, docs-scanner, school-api, school-admin | Done. Out-of-band runtime change only; `down` deletes every service anyway. While these counts differ from Terraform, a Testing deploy round during this session may be refused by its plan guard (harmless: no pins move) |
| Migrations by hand | RunTask identity-migrate:30, then work-migrate:38 and control-migrate:9 (SGs `*-migrate`) | All exit 0. Docs and School migrations not run (their services are off) |
| Health | ELB target health | 7 of 7 running target groups healthy: identity, work-api, work-admin, work employee portal, work manager portal, control-api, control-portal. Docs and School groups empty (off) |

Running task definitions: identity:34, work-api:42, work-admin:39, work-employee-portal:24,
work-manager-portal:24, control-api:10, control-portal:9.

## Phone apps [V]

No new build needed: #182 and #183 do not change the app (only `apps/mobile/.gitignore`).

- Android: [munaxa-work-testing-1.0.48.apk](https://github.com/munaxa/munaxa-work/releases/tag/work-mobile-testing-1.0.48) (built from `64d2e28`, work#181)
- iPhone: [work-mobile-iphone-testing-1.0.83](https://github.com/munaxa/munaxa-work/releases/tag/work-mobile-iphone-testing-1.0.83) (same commit)

## Links given to the owner

- Work admin: https://work.test.munaxa.com
- Employee website: https://work.test.munaxa.com/me
- Manager website: https://work.test.munaxa.com/team

## Auto-stop

Testing stops by itself at 14:00 UTC (17:00 Amman), second try 14:30 UTC. Later stop or extension =
addendum in this folder.
