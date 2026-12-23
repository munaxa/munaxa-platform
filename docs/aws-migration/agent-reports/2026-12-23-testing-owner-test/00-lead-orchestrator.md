# 23 Dec 2026: Testing started with everything merged (all apps on)

Owner request (Tamer, 23 Dec 05:43 UTC, 08:43 Amman): "Start testing". Coordinator note: all merged
work live, plus test employee AMCO282 (owner ask 22 Dec 16:31 UTC, "Also add an employee with number amco282").

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| AWS connector | Signed out at start; owner signed in again 05:45 UTC | OK (root, account 229251310592) |
| Testing pins | `nonprod/testing-images.json` last written 00:53 UTC by a scheduled Testing deploy; ECR tags of the pinned digests checked. Extra dispatch [51259092913](https://github.com/munaxa/munaxa-platform/actions/runs/51259092913) found nothing newer | Work `6573688` (work#194 one employee page, #195 Ignore number + site name, #196 first in / last out, #197 connector settings, #198 attendance day page), Docs `fadd9a3` (docs#214, #215), School `5874fb3` (school#73-#75), Identity `4b75401`, Control `cef2bed` |
| Infra | No infra/scripts/workflow change on main since the 22 Dec apply (platform#559) | No Terraform apply or owner Approve needed |
| H-20 arm | `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-23T11:45:00Z | ARMED: P `munaxa-nonprod-session-cleanup-p-20261223t1145`, S `...-s-20261223t1215`; 8/8 gate checks true |
| Testing up | [run 51259485316](https://github.com/munaxa/munaxa-platform/actions/runs/51259485316) (hard_stop_utc 11:45) | Success, 13 services |
| Migrations by hand | RunTask identity-migrate:33, then work-migrate:45, docs-migrate:14, control-migrate:12, school-migrate:13 (SGs `*-migrate`) | All exit 0 (Work: one employee page + fingerprint ignore migrations; School: old console/billing tables dropped, owner agreed 22 Dec) |
| Health | ELB target health | 11 of 11 target groups healthy |
| AMCO282 | Loader secret restored, Identity `mfa-reset` of the Testing loader account (identity:38 override, applied), then work-demo-loader:47 override `load-connector-test.mjs` with FIRST=282 LAST=282 | 14 records created (person, work e-mail, employment AMCO282, assignment, activation, contract, annual + sick days, schedule, basic/housing/transport pay, Jordan payroll profile); RESULT activeWithNumber 1, problems none. Loader secret scheduled for deletion again (22 Jan 2027) |

Running task definitions: identity:38, work-api:50, work-admin:46, work-employee-portal:31,
work-manager-portal:31, docs-api:22, docs-web:16, docs-scanner:11, docs-cloud-setup:7, school-api:16,
school-admin:16, control-api:14, control-portal:12.

## Phone apps [V]

Already built from `d358e99` (work#196 first in / last out), later Work commits touch only the admin
site and the connector, so no new build:

- Android: [work-mobile-testing-1.0.50](https://github.com/munaxa/munaxa-work/releases/tag/work-mobile-testing-1.0.50)
- iPhone: [work-mobile-iphone-testing-1.0.95](https://github.com/munaxa/munaxa-work/releases/tag/work-mobile-iphone-testing-1.0.95)

## Links

- Work https://work.test.munaxa.com, Docs https://docs.test.munaxa.com, School https://school.test.munaxa.com,
  Control https://operator-test.munaxa.com. Sign-in: owner's own Munaxa account.

## Not done here

- Control New customer in the cloud (Work + Docs): belongs to the thread "Improve the Control website";
  the coordinator tells it Testing is up.

## Auto-stop

Testing stops by itself at 11:45 UTC (14:45 Amman), second try 12:15 UTC (the arm script allows at most
6 hours ahead). Later stop or extension = addendum in this folder.
