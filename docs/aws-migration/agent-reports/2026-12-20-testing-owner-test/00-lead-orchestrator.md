# 20 Dec 2026: Testing started for the owner's test (new Docs work, all apps on)

Owner request (Tamer, 20 Dec 05:23 UTC, 08:23 Amman): "Have we done? Start testing". Coordinator
note: all apps at latest main, Docs on (the new Docs work of 19 Dec is what the owner tests).

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| Changes since the 17 Dec stop | Work `4d450f8` (work#184 31 owner fixes, #185 pay setup history + approver-only tick, #186 image fix, #187 cloud setup). Docs `c300b32` (docs#202 image fix, #203/#204 cloud setup, #205 document number footer, #206 DWG PDF copy, #207 drawing templates, #208 walkthrough fixes, #209 remaining fixes). Identity `5bd8051` (#84, #85, #86). Control `57b624a` (control#31 website redesign, #32). School `12ae130` (#65 image fix) | Migrations: Work 3 (`20261217120000_payroll_result_checks`, `20261217200000_pay_setup_history`, `20261218100000_cloud_setup_tenant`), Docs 1 (`20261219100000_working_role_defaults`). No Work role catalogue change and no Identity role change, so no roles reseed. Infra for cloud setup already applied 18 Dec (platform#505) |
| Testing pins | Scheduled Testing deploys had already moved every pin (last move: run [50516716748](https://github.com/munaxa/munaxa-platform/actions/runs/50516716748), docs f8eb3c1 -> c300b32) | No deploy needed; all five apps at latest main |
| AWS connector | Signed out at start; owner signed in again 05:28 UTC | OK (root, account 229251310592) |
| H-20 arm | connector `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-20T11:30:00Z | ARMED: P `munaxa-nonprod-session-cleanup-p-20261220t1130`, S `...-s-20261220t1200`; all 8 gate checks true |
| Testing up | [run 50586293231](https://github.com/munaxa/munaxa-platform/actions/runs/50586293231) (hard_stop_utc 11:30) | Success; 13 services incl. the new `docs-cloud-setup` |
| Docs one-time setup | RunTask docs-db-admin:2 (SG db-admin), left from 18 Dec cloud setup (CREATEDB for `edms_owner`, directory database `edms_directory`) | Exit 0 |
| Migrations by hand | RunTask identity-migrate:32, then work-migrate:40, docs-migrate:11, control-migrate:10, school-migrate:11 (SGs `*-migrate`) | All exit 0. docs-api restarted 3 times before the Docs migration finished, then steady |
| Health | ELB target health | 11 of 11 target groups healthy (identity, work-api, work-admin, both Work portals, docs-api, docs-web, school-api, school-admin, control-api, control-portal) |

Running task definitions: identity:37, work-api:45, work-admin:41, work-employee-portal:26,
work-manager-portal:26, docs-api:18, docs-web:13, docs-scanner:8, docs-cloud-setup:3, school-api:14,
school-admin:14, control-api:11, control-portal:10.

## Phone apps [V]

No app change since work#184, so no new build:

- Android: [work-mobile-testing-1.0.49](https://github.com/munaxa/munaxa-work/releases/tag/work-mobile-testing-1.0.49) (from `f16b3de`)
- iPhone: [work-mobile-iphone-testing-1.0.91](https://github.com/munaxa/munaxa-work/releases/tag/work-mobile-iphone-testing-1.0.91) (same commit)

## Links given to the owner

- Docs: https://docs.test.munaxa.com
- Work admin: https://work.test.munaxa.com (employee /me, manager /team)
- School: https://school.test.munaxa.com
- Control: https://operator-test.munaxa.com
- Sign-in: the owner's own Munaxa account (admin.tamer), as before.

## New to try

- Docs: "Doc. No.: NUMBER-R<rev>" footer on approved documents (viewer, print, Download approved copy;
  Word/Excel/PowerPoint copies carry it inside the file; "Document number fields" list); DWG drawings
  get a PDF copy with the number in the title block; roles work from day one; library Access screen;
  Reopen after Request changes / Reject; approver pickers in workflows; Publish on approval; strict
  check-in (same file name, identical content refused, goes to approval).
- Work: the 31 fixes from 17 Dec (work#184) and pay setup history / approver-only tick (work#185).
- Control: redesigned website (Home "Needs you", New customer in 5 steps, pause/payment received);
  New customer with Work or Docs in the cloud now sets the company up by itself (first live try).

## Not done here

- Control New customer with Work + Docs in the cloud (planned check from 18 Dec): left for the owner's
  test, since it creates a real test customer.
- Office (Word/Excel/PowerPoint) view/print in Docs still needs LibreOffice in the image (open from 19 Dec).

## Auto-stop

Testing stops by itself at 11:30 UTC (14:30 Amman), second try 12:00 UTC (the arm script allows at
most 6 hours ahead). Later stop or extension = addendum in this folder.
