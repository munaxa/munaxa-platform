# 14 Dec 2026: Testing started for the owner's test (newest Work and Identity)

Owner request (Tamer, 14 Dec 05:35 UTC, 08:35 Amman): "Start test and dont forget to check the speed and security".

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| AWS connector | Signed out at start; owner signed in again 05:50 UTC | OK |
| Work main CI | CI [49155754690](https://github.com/munaxa/munaxa-work/actions/runs/49155754690), publish [49157320157](https://github.com/munaxa/munaxa-work/actions/runs/49157320157) green for `203bc5a` (no Gradle flake this time) | Work `203bc5a` available |
| Identity main | CI [49119848780](https://github.com/munaxa/munaxa-identity/actions/runs/49119848780), publish [49120291134](https://github.com/munaxa/munaxa-identity/actions/runs/49120291134) green | Identity `e54e751` available |
| Other apps | Control `0aec28d`, Docs `cd02199`, School `14c8125`: unchanged since the last start, CI and publish green | Same as 13 Dec |
| Testing deploy | Already done by the scheduled CD run [49183578003](https://github.com/munaxa/munaxa-platform/actions/runs/49183578003) (00:13 UTC, Testing down): plan 0 add, 0 change, 11 replace (task definitions only) | Pins in `nonprod/testing-images.json` checked: `work_api` = tag `testing-sha-203bc5a…`, `identity_api` = tag `testing-sha-e54e751…` |
| Nonprod infrastructure | Only `docs/` changes on platform main since 13 Dec (#430-#444) | No apply needed, no owner Approve needed |
| H-20 arm | connector `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-14T11:45:00Z (script allows H at most 6 hours ahead) | ARMED: P `...-p-20261214t1145`, S `...-s-20261214t1215` (14:45 / 15:15 Amman); all 8 gate checks true |
| Testing up | [run 49222644273](https://github.com/munaxa/munaxa-platform/actions/runs/49222644273) | Success (its migrations job is skipped on dispatch, as before) |
| Migrations by hand | RunTask identity-migrate:27, work-migrate:31, control-migrate:8, docs-migrate:7, school-migrate:7 (SGs `*-migrate`) | All exit 0 (Work includes the 13 Dec migrations) |
| seed-work-roles | work-demo-account:24 (Identity `e54e751`) override `seed-work-roles.mjs --organisation munaxa-group --testing-personas --environment testing`, owner variables unset, `IDENTITY_BASE_URL=https://id.test.munaxa.com`, SG db-admin | Exit 0 |
| Loader secret | Restored for the seed task to start, then DeleteSecret with a 30-day window | Deletion now 13 Jan 2027. Value never read |
| Identity restart | ECS force new deployment | New task healthy ~06:17 UTC |
| Health | ELB target health | 11 of 11 target groups healthy |

## Phone apps [V]

Both built from Work `203bc5a` (work#161):

- Android: [munaxa-work-testing-1.0.37.apk](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-testing-1.0.37/munaxa-work-testing-1.0.37.apk)
- iPhone (unsigned, install with Sideloadly as in [the 11 Dec guide](../2026-12-11-work-iphone-app/01-WINDOWS-INSTALL-GUIDE.md)): [munaxa-work-iphone-testing-1.0.40.ipa](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-iphone-testing-1.0.40/munaxa-work-iphone-testing-1.0.40.ipa)

## What is new for the owner to test (since 13 Dec morning)

- work#157-#159 + identity#78: all 27 owner fixes from the 13 Dec test (leave/hourly leave, bonus, 9 reports, letters, announcements, assets custody, structure, Users and roles with add-on roles, admin Home and Approvals).
- work#160: only approved salary changes are paid; Home "Without a login" and "Without payroll profile" counts; "Pay date" and "Pay changes this month"; app stand-in note; approval step time limits.
- work#161: app "No connection" bar at the top; nothing is sent while offline.

## Speed and access security re-check

Handed to the thread "Check Work website speed and access security" (audit report
[2026-12-13-work-speed-and-access-security](../2026-12-13-work-speed-and-access-security/)) at ~06:20 UTC with the hosts and
test accounts. Its live results go in its own report folder. Nothing is built until the owner picks fixes.

## Auto-stop

Testing stops by itself at 11:45 UTC (14:45 Amman), second try 12:15 UTC. It can be re-armed later in the day to
extend, before 21:00 UTC (the nightly backstop).
