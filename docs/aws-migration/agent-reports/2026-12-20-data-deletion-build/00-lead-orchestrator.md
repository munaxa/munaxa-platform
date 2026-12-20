# Deleting a cancelled customer's data after 90 days: build (20 Dec 2026)

Owner decision 20 Dec 2026, 14:27 UTC (card "Yes, 90 days, build it"): after a cloud subscription is
cancelled, the customer's data stays **export-only for 90 days**, then is **deleted within 30 more
days**, and **backups are gone within 35 days after that**. Reminder emails go out 30 and 7 days
before. The research behind the 90 days is in [2026-12-20-data-after-cancelling](../2026-12-20-data-after-cancelling/).

Labels: **[V]** verified here, **[O]** owner action required.

## What was built (six repositories, branch `claude/project-thread-vsncb5`)

| PR | What it does |
| -- | ------------ |
| munaxa-control#37 | Control keeps the clock. On a cancel it records a deletion row (90 days). A sweep sends the 30-day and 7-day reminders (English and Arabic, through Resend when `CONTROL_EMAIL_TRANSPORT=resend`). A deletion is handed to the product only after the 7-day reminder, or after an operator records "We told them another way"; a late reminder moves the date to 7 days after it. Products read `GET /api/v1/products/:p/deletions` and report back. Operator buttons: hold, release, "Delete the data early" (waits 48 hours, can be undone, emails the customer). Each item carries Control's signed deletion (ES256, licence key, typ `munaxa-organisation-deletion`, 1 hour). Control shows what Identity did with the organisation. |
| munaxa-identity#87 | `POST /api/auth/oidc/organisations/close` removes the sign-in organisation the product made: **erased** (every row), **closed** (people who use their password elsewhere keep it, nothing else), or **left** (an organisation shared with other products is only let go of). Needs Control's signed deletion for this organisation, product and deletion. Each close is recorded in `identity_organisation_closure`, which outlives the organisation. |
| munaxa-docs#211 | `docs-cloud-setup` deletes: closes the customer, erases every version of its files, drops its database once every process lets go, asks Identity to close the organisation, removes the directory row, reports. |
| munaxa-work#189 | A separate task, `node dist/cloud-deletion.js` (`WORK_CLOUD_DELETION=enabled`, owner role): Identity first, then `app_close_tenant` (nobody resolves to the company), erases every file version, then one hour later `app_purge_tenant` (every row, finished payroll included, then members who work nowhere else). Only companies Control's New customer made. `work_app` cannot run either function. |
| munaxa-school#68 | A separate process, `node dist/deletion.js` (`SCHOOL_DELETION=enabled`): suspends the school and ends its sessions, Identity, erases every file version, deletes every row of the school, deletes its group when no school is left. Only schools Control's New school made. |
| munaxa-platform#527 | S3 endpoint passes the version actions; `docs-cloud-setup` may erase versions; new `work-cloud-deletion` task (off unless `work_data_deletion`), the owner's URL as its database, its own S3 rights; work-api and school-api have no delete-version rights; `control_email_config` (off by default). |
| munaxa/munaxa#278 | Terms of use section 3 and a privacy pointer. **Not merged: a lawyer checks it first, and it should go live together with the deletion.** |

## Security review

An independent review ([2026-12-20-data-deletion-security-review](../2026-12-20-data-deletion-security-review/))
found 0 Critical, 0 High, 4 Medium, 5 Low, 4 Info. All were fixed:

| Finding | Fix |
| ------- | --- |
| M-1 the client secret alone could erase an Identity organisation | Identity requires Control's signed deletion (identity f2dbc97, control 48f084e) |
| M-2 delete powers in the internet-facing Work and School APIs | deletion runs only in its own process/task; APIs keep no version rights; `work_app` cannot close or purge (work 8b02c26, school 8c91aeb, platform 0a16fa5) |
| M-3 a deletion could happen without any reminder | handed out only after the 7-day reminder or a recorded "told them" (control 48f084e) |
| M-4 "delete now" was instant | waits 48 hours, can be undone, emails the customer |
| L-1 Work purge functions executable by PUBLIC | revoked from PUBLIC and `work_app` (migration and runtime-grants.sql) |
| L-2 any tenant Control names could be deleted | Work: only cloud-setup bindings (worker and database); School: only schools with an Identity organisation |
| L-3 no lasting record of an Identity erase | `identity_organisation_closure` |
| L-4 a "left" organisation was invisible | products report the result; Control shows it |
| L-5 School not closed before the purge | suspended and sessions ended first |
| I-2 workers in every API copy | one-copy tasks |
| I-4 School group row left behind | deleted with its last school |
| I-1 RDS final snapshot | see below |

## Checks [V]

- Control: API 154 tests, portal 79, deletion e2e 11 (real PostgreSQL).
- Identity: all 770 integration tests (real PostgreSQL + Redis), including 7 close tests (erase, by id, refusals of bad approvals, left, kept home, closure records).
- Docs: 1,179 API tests.
- Work: 980 API tests, config 124, purge integration 7 (real PostgreSQL, runtime role refused), and a live run as a non-superuser owner (close, purge, hand-bound company refused).
- School: 572 unit tests, deletion e2e 6 (real PostgreSQL).
- Platform: 274 Terraform tests (mocked AWS), validate and fmt clean.

## What it does not delete, said plainly

- **Backups.** RDS automatic backups expire after 35 days; S3 old versions after 30 days. The terms say so.
- **I-1: the RDS final snapshot** taken if the whole database instance is ever deleted is kept until someone deletes it. It is not part of a customer deletion. When an environment is retired, the operator deletes that snapshot within 35 days or the terms are not met.
- **Own-server (on-premises) customers**: their data is on their servers; nothing here touches it.
- Control keeps the customer's name, subscription and invoices (Munaxa's own business records).
- Control signs one approval per waiting deletion on every 30-second pass (one KMS Sign call each). Deletions are rare, so the cost is negligible; noted by the re-check.

## Nothing is deployed. Steps to switch it on [O]

1. A lawyer checks the terms text in munaxa/munaxa#278.
2. Resend key: put `CONTROL_EMAIL_RESEND_API_KEY` into `<env>/control-api`, pin its version, set `control_email_config` (sender on a verified domain). Without it no reminder is sent, so Control hands out no deletion.
3. New images of Control, Identity, Docs, Work (from these PRs once merged) and their migrations.
4. Work: set `work_data_deletion = true` (needs `cloud_setup`). The CD deployer policy must allow the new `work-cloud-deletion` roles (an owner-approved policy change, as for docs-cloud-setup).
5. School: its deletion task waits for School's New school settings in this stack (the deployment's Identity client); until then cloud schools are neither made nor deleted in AWS.
