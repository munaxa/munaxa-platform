# 10 Dec 2026: Testing started for the owner's test (newest Work and Identity)

Owner request (Tamer, 10 Dec 05:12 UTC): "Start".

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| AWS connector | Signed out at start; owner signed in again 05:20 UTC | OK |
| Work main CI | [run 48421788607](https://github.com/munaxa/munaxa-work/actions/runs/48421788607): Mobile job failed on a Gradle plugin download (network), so the image publish for `9956472` (work#145) was skipped. One re-run of the failed job: green, images published | Work `9956472` available |
| Work documents bucket (platform#402) | Scheduled Testing deploy 9 Dec 15:36 UTC ([48338446248](https://github.com/munaxa/munaxa-platform/actions/runs/48338446248)) refused it, as designed (not images only). Intent [platform#409](https://github.com/munaxa/munaxa-platform/pull/409), apply [48481272602](https://github.com/munaxa/munaxa-platform/actions/runs/48481272602) approved by the owner twice | Plan matched exactly (9 add, 1 change, 1 replace); bucket `munaxa-nonprod-work-files-<account>`, work-api task role |
| First Testing deploy | [48481738518](https://github.com/munaxa/munaxa-platform/actions/runs/48481738518) | **Failed half way**: `iam:PassRole` denied for the new `munaxa-nonprod-work-api-task` role. 10 task definitions were replaced, work-api's was removed from the state and not created; no pins recorded |
| CD PassRole fix | [platform#410](https://github.com/munaxa/munaxa-platform/pull/410) (bootstrap `testing_cd_task_roles` + one role); owner said yes on a card 05:51 UTC; live policy `munaxa-shared-deployer-nonprod-cd` v3 via the root connector (one ARN added to `CdPassTaskRolesOnly`, condition unchanged) | OK |
| Repair | CD then refused (`work_api task definition: not a replacement`, run 48483666236). Intent [platform#411](https://github.com/munaxa/munaxa-platform/pull/411), apply [48485612870](https://github.com/munaxa/munaxa-platform/actions/runs/48485612870) approved by the owner twice | Plan matched exactly (1 create, 10 replace with the recorded pins) |
| Testing deploy | [48486118934](https://github.com/munaxa/munaxa-platform/actions/runs/48486118934) | Work `d47e4db` -> **`9956472`**, Identity `ead58ca` -> **`c720e59`** |
| H-20 arm | connector `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-10T12:15:00Z (the script allows H at most 6 hours ahead) | ARMED: P `...-p-20261210t1215`, S `...-s-20261210t1245`; all 8 gate checks true |
| Testing up | [run 48486536166](https://github.com/munaxa/munaxa-platform/actions/runs/48486536166) | Success (its migrations job is skipped on dispatch, as before) |
| Migrations by hand | RunTask identity-migrate:24, work-migrate:25, control-migrate:8, docs-migrate:7, school-migrate:7 (SGs `*-migrate`) | All exit 0. Work: documents, attendance audit fixes (`20261209220000_attendance_audit_fixes`), payroll audit fixes, overview pages |
| seed-work-roles | work-demo-account (Identity `c720e59`) override `seed-work-roles.mjs --organisation munaxa-group --testing-personas --environment testing`, `IDENTITY_BASE_URL=https://id.test.munaxa.com`, SG db-admin | Exit 0 (17 role definitions, "only HR corrects punches" from identity#75) |
| Loader secret | Restored for the seed task to start, then DeleteSecret with a 30-day window | Deletion now 9 Jan 2027. Value never read |
| Identity restart | ECS force new deployment | New task healthy |
| Health | ELB target health | 11 of 11 target groups healthy |
| DNS | Route 53 `testing-edge.munaxa.com` alias -> ALB | Automatic |

## Payroll profiles (Munaxa Group) [V]

Payroll now treats an employee without a Jordan payroll profile as a review point (work#144). Read-only check in the
Work database (tenant of munaxa-group, a read-only transaction): **28 active employments, 26 with a Jordan profile.**
Missing: **EMP-2026-000003** and **EMP-2026-000004** (added by hand during earlier tests). Not filled in by Claude:
their residency, nationality and family facts are the owner's own test entries, so the owner adds them on each
person's payroll profile page (or asks Claude to give them the standard resident Jordanian profile).

## What is new for the owner to test

- The 17 fixes from the 9 Dec test (work#142, identity#75), with Work documents now stored in S3.
- New Attendance and Payroll overview pages (work#143).
- Payroll audit fixes (work#144): a month is paid once, a review list to tick before approval, Jordan SSC wage rules.
- Attendance audit fixes (work#145), including the new hourly housekeeping job and missed-punch alerts.
  HR phones must sign in once more so the alerts reach them.

## Android app

APK **1.0.26**: [munaxa-work-testing-1.0.26.apk](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-testing-1.0.26/munaxa-work-testing-1.0.26.apk)
(release `work-mobile-testing-1.0.26`, 9 Dec 15:01 UTC).

## Stop

Testing stops automatically at 12:15 UTC (15:15 Amman), with S at 12:45 UTC and the 19:17 UTC backstop.
Logins: as in [2026-12-05-work-test-people](../2026-12-05-work-test-people/) (org munaxa-group).
