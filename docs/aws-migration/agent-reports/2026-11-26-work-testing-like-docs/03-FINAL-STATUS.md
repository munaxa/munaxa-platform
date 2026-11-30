# 03 - Work on Testing: final status (30 Nov 2026)

**Result: DONE.** Munaxa Work runs on Testing in the same state as Docs: Identity sign-in, a Control
licence, and demo starter data. Owner approvals: 26 Nov 12:35 UTC (Testing-only OpenSSL exception) and
12:40 UTC ("Yes, all Work Testing steps").

## What is live

| Item | Evidence |
|---|---|
| Work api image `testing-60065ed` (`sha256:3462ef54...f4f3d`, includes work#63 `--admit-member`) | combined apply run 46269923505, 29 Nov 13:58 UTC; work-api task definition rev 2 |
| work-api bundle version `54859853-5a73-45af-be2d-f84ccb3bfc29` (Control credential `work-api`, owner custody script 29 Nov 09:03 UTC) | Secrets Manager metadata only; work-api rev 2, db-admin rev 6 |
| Identity image `testing-c75c3f3` (`sha256:4f2d9a3c...f03f`) contains identity#35 `role-assign` (ab390ae is an ancestor of c75c3f3) | ECR DescribeImages tags; `git merge-base --is-ancestor` |
| Work database migrated, 10 roles seeded, Work tenant `01a22667-9d61-7a50-9c60-f16f269f9e00` bound to organisation munaxa-group | E-1 runs 29 Nov (file 02) |
| Operator membership in the Work tenant and `work-testing-org-admin` role; owner signed in to Work | done 30 Nov about 11:57 UTC by the thread "Bring Testing up for owner testing"; the Control subscription was added by the owner in Control |

## Cleanup

- One-run secret `munaxa-nonprod/work-demo-loader/munaxa-group` scheduled for deletion 30 Nov 13:14 UTC
  (7-day recovery window, deletion date 2026-12-07T13:14 UTC). It was checked first: there were no running
  tasks in `munaxa-nonprod`, and the secret is not Terraform managed (ops.tf: created right before the run,
  deleted right after). No secret value was read.

## Follow-ups (not blocking)

- The Testing-only OpenSSL exception (D-SSL) expires 2026-12-01T00:00:00Z. After that, Testing `up` is
  refused until the images are rebuilt on OpenSSL 3.5.10.
- Rerunning the demo loader needs a new one-run secret (same name, after the recovery window, or a restore).
- Testing is brought up and down only on the owner's word (30 Nov 13:13 UTC: do not start it after approval).
