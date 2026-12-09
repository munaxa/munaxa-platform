# 9 Dec 2026: Testing started for the owner's test (latest Work)

Owner request (Tamer, 9 Dec 08:52 UTC): "Start test".

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| AWS connector | Signed out at start; owner signed in again 09:07 UTC | OK |
| Testing deploy (newest images) | Scheduled runs [48114203011](https://github.com/munaxa/munaxa-platform/actions/runs/48114203011) and [48215697647](https://github.com/munaxa/munaxa-platform/actions/runs/48215697647) while down; dispatch [48265184024](https://github.com/munaxa/munaxa-platform/actions/runs/48265184024) found nothing newer | Work 597a779 -> 41be977 -> **82fd740**; Identity e3bc16e -> 21c27d4 -> **ead58ca** |
| Nonprod apply | Not needed: no infrastructure change on main since the 8 Dec apply | - |
| H-20 arm | connector `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-09T15:00:00Z | ARMED: P `...-p-20261209t1500`, S `...-s-20261209t1530`; all 8 gate checks true |
| Testing up | [run 48267731267](https://github.com/munaxa/munaxa-platform/actions/runs/48267731267) | Success |
| Migrations by hand | RunTask identity-migrate:21, control-migrate:8, docs-migrate:7, school-migrate:7, work-migrate:21 (SGs `*-migrate`, public IP on) | All exit 0. Work gets the payroll (work#128-#133), work from home (work#135) and announcements (work#139/#140) migrations |
| seed-work-roles | work-demo-account:18 (Identity `ead58ca`) override `seed-work-roles.mjs --organisation munaxa-group --testing-personas --environment testing`, env `IDENTITY_BASE_URL=https://id.test.munaxa.com` | Exit 0 (announcement rights from identity#74) |
| Loader secret | First seed task could not start: secret `munaxa-nonprod/work-demo-loader/munaxa-group` was in scheduled deletion. RestoreSecret, seed, then DeleteSecret with 30-day window | Deletion now 8 Jan 2027. Value never read |
| Identity restart | ECS force new deployment | New task healthy |
| Health | ELB target health | 11 of 11 target groups healthy |
| DNS | Route 53 `testing-edge.munaxa.com` alias -> new ALB `munaxa-nonprod-707139147` | Automatic, no owner DNS step |

## What is new for the owner to test

- Payroll accountant and legal items (work#128-#133): payroll journal, tax lists, cost reports, overtime, leave payout,
  end of service, payslip PDF with logo, tax certificate, loans and advances, IBAN and bank transfer list.
- The 12 fixes from the 8 Dec test (work#135) and the new app home cards (work#137).
- Waiting counts for managers (work#138).
- Company announcements, including planned sending (work#139, work#140, identity#74).

Owner steps: as HR, press **"Add the usual claim types"** again to get the Work from home type (delete an old
Work from home leave type if one is still there), and check that Annual leave shows the right days (31 was
seen on 8 Dec).

## Android app

APK **1.0.25** ([Mobile Testing APK run 48158997085](https://github.com/munaxa/munaxa-work/actions/runs/48158997085),
built from Work `2b72ac4`, the last mobile change; artifact expires 11 Dec 21:00 UTC).

## Stop

Testing stops automatically at 15:00 UTC (18:00 Amman), with S at 15:30 UTC and the 21:00 UTC backstop.
Logins: as in [2026-12-05-work-test-people](../2026-12-05-work-test-people/) (org munaxa-group).
