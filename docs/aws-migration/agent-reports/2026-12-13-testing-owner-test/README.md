# 13 Dec 2026: Testing started for the owner's test (newest Work and Identity)

Owner request (Tamer, 13 Dec 07:56 UTC, 10:56 Amman): "Start test".

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| AWS connector | Signed out at start; owner signed in again 08:01 UTC | OK |
| Work main CI | [run 49082884355](https://github.com/munaxa/munaxa-work/actions/runs/49082884355): Mobile job failed on a Gradle plugin download (network, same as 10 Dec), so the image publish for `5827a0a` was skipped. One re-run of the failed job: green; publish [49085391490](https://github.com/munaxa/munaxa-work/actions/runs/49085391490) green | Work `5827a0a` available |
| Identity main | CI + publish [49076940387](https://github.com/munaxa/munaxa-identity/actions/runs/49076940387) green | Identity `81ae0b7` available |
| Nonprod infrastructure | No platform change outside `docs/` since the 10 Dec apply (#411) | No apply needed, no owner Approve needed |
| Testing deploy | [run 49086084668](https://github.com/munaxa/munaxa-platform/actions/runs/49086084668) | Identity `8cdc440` -> **`81ae0b7`**, Work `9c78118` -> **`5827a0a`**; plan 0 add, 0 change, 11 replace (task definitions only) |
| H-20 arm | connector `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-13T14:00:00Z (script allows H at most 6 hours ahead) | ARMED: P `...-p-20261213t1400`, S `...-s-20261213t1430` (17:00 / 17:30 Amman); all 8 gate checks true |
| Testing up | [run 49086393806](https://github.com/munaxa/munaxa-platform/actions/runs/49086393806) | Success (its migrations job is skipped on dispatch, as before) |
| Migrations by hand | RunTask identity-migrate:26, work-migrate:30, control-migrate:8, docs-migrate:7, school-migrate:7 (SGs `*-migrate`) | All exit 0 |
| seed-work-roles | work-demo-account:23 (Identity `81ae0b7`) override `seed-work-roles.mjs --organisation munaxa-group --testing-personas --environment testing`, owner variables unset, `IDENTITY_BASE_URL=https://id.test.munaxa.com`, SG db-admin | Exit 0 (17 role definitions written) |
| Loader secret | Restored for the seed task to start, then DeleteSecret with a 30-day window | Deletion now 12 Jan 2027. Value never read |
| Identity restart | ECS force new deployment | New task healthy 08:41 UTC |
| Health | ELB target health | 11 of 11 target groups healthy |
| DNS | Route 53 `testing-edge.munaxa.com` alias -> ALB | Automatic, no owner DNS step |

## Phone apps [V]

Both built from Work `5827a0a` (work#156):

- Android: [munaxa-work-testing-1.0.33.apk](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-testing-1.0.33/munaxa-work-testing-1.0.33.apk)
- iPhone (unsigned, install with Sideloadly as in [the 11 Dec guide](../2026-12-11-work-iphone-app/01-WINDOWS-INSTALL-GUIDE.md)): [munaxa-work-iphone-testing-1.0.18.ipa](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-iphone-testing-1.0.18/munaxa-work-iphone-testing-1.0.18.ipa)

Phones sign in once more after this update; from then on the app stays signed in until Sign out or reinstall.

## What is new for the owner to test (since 10 Dec afternoon)

- work#150: 10 Dec admin fixes, Hiring add/edit, Growth out of the menu.
- work#151 + identity#76: employees ask HR to fix a missed punch from the alert; no offline punching.
- work#152: admin redesign step 2 (Employment, Attendance tabs, Leave tabs, claims split).
- work#153: iPhone app (unsigned Testing build).
- work#154: payroll matches the accountant's payslip (yearly tax, site allowance outside SSC, provident fund, extra salaries a year).
- work#155: payslip look B (totals on top).
- work#156 + identity#77: phone app stays signed in; HR "End sign-in" / "Let them sign in again".

## Auto-stop

Testing stops by itself at 14:00 UTC (17:00 Amman), second try 14:30 UTC. It can be re-armed later in the day to
extend, before 21:00 UTC (the nightly backstop).
