# Docs and Work cloud setup on AWS (18 Dec 2026)

Owner ask (18 Dec 06:47 UTC, thread "Improve the Control website"): **"Setup aws"**, read as: give
AWS what Docs and Work need to make a new cloud customer by themselves (built 17 Dec, report
[2026-12-17-docs-work-cloud-setup](../2026-12-17-docs-work-cloud-setup/)).

## Result

- **[V] All code and AWS configuration is written, checked in CI and merged. It is OFF**
  (`cloud_setup` is not set in `envs/nonprod.tfvars`), so the Testing plan does not change.
- **[O] Switching it on needs the AWS connector and a Testing start.** The AWS connector was
  disconnected in this session and would not reconnect (owner tried). Testing is OFF (owner rule),
  so the database is stopped. The steps below run in a fresh thread at the next Testing start.

## What changed

| PR | What |
| -- | ---- |
| munaxa-identity#86 | `IDENTITY_OIDC_CLIENT_SECRETS_CLOUD`: a third secret slot for client secrets, joined with the other two (a client listed twice is refused). Config tests 113/113. |
| munaxa-docs#204 | **No second copy of any database password.** Docs reaches the directory database and each cloud customer's database with the logins the deployment already holds, only the database name swapped (`TENANT_DIRECTORY_DATABASE`, `TENANT_CLOUD_DATABASE_TEMPLATE`). The setup task derives its three URLs from `DATABASE_MIGRATION_URL`. Each new customer database is closed to PUBLIC (only `edms_app`, and `edms_backup` if present, may connect). Cloud client secret in `MUNAXA_SIGN_IN_CLIENT_SECRETS_CLOUD`. ADR-0027 updated. |
| munaxa-platform#504 | `infra/aws/stack/cloud-setup.tf` + `variable "cloud_setup"`: two Identity clients for organisation `*` (one per product, both allowed to create organisations and invite), Work `WORK_CLOUD_SETUP=enabled` + its client, Docs directory/template settings + its client, a new long-running `docs-cloud-setup` task (API image, `node apps/api/dist/cloud-setup.js`, no port, network only 5432 to the database and 443 out), and docs-db-admin adds `CREATEDB` to `edms_owner` and creates `edms_directory`. Mocked-provider tests `tests/cloud-setup.tftest.hcl` (on, off, wrong ids, Identity provider off). |

Secrets: the deployer role may not write secret values (bootstrap `iam.tf`), so the three client
secrets are written inside AWS by the operator and Terraform reads only their metadata and pins
each version, like every other secret here.

## Switch-on steps (next Testing start, fresh thread with the AWS connector) [O]

1. In Secrets Manager (`munaxa-nonprod/`), create three secrets with values generated in AWS
   (`get-random-password`, never shown): A for Work, B for Docs.
   - `identity-oidc-cloud-clients`: `{"CLIENT_SECRETS": "work-nonprod=A,docs-nonprod=B"}`
   - `work-cloud-setup-client`: `{"CLIENT_SECRET": "A"}`
   - `docs-cloud-setup-client`: `{"CLIENT_SECRETS": "docs-nonprod=B"}`
2. In `envs/nonprod.tfvars` set
   `cloud_setup = { work_client_id = "work-nonprod", docs_client_id = "docs-nonprod" }`, add the
   three version ids to `secret_version_ids`, and pin new images of Identity, Work, Docs and
   Control (all four changed since the last Testing). Update `nonprod.expected-changes.json`.
3. Apply (owner Approve in GitHub), then run the `docs-db-admin` task once (CREATEDB +
   `edms_directory`), then start `docs-cloud-setup`.
4. Check: Control New customer with Work and Docs in the cloud; both reach "done" and the admin
   gets the invite.

## Open

- **[R] Review L-1 follow-up:** Work's setup worker still uses the `work_app` database role. Its
  own role needs a Work migration + secret; tracked for a later round.
- **[U]** Terraform could not run in this session (download blocked); format, validate and plan
  tests ran in CI only.

## Addendum, 18 Dec 13:30 UTC: switch-on started (AWS connector connected)

- **[V] Step 1 done:** the three secrets were created inside AWS by the root connector (KMS
  `alias/munaxa-nonprod-data`, values from `GetRandomPassword`, never returned). Versions:
  identity-oidc-cloud-clients `3d0707dc…`, work-cloud-setup-client `afc328dc…`,
  docs-cloud-setup-client `ea0e9e62…`.
- **[V] Images:** Testing's continuous deployment had already moved Identity (5bd8051), Work
  (4d450f8), Control (57b624a) and Docs (3fa4b54) to builds that contain all the changes; no
  pin is needed in `nonprod.tfvars`.
- **Step 2 (this PR):** `cloud_setup` and the three pins in `nonprod.tfvars`;
  `nonprod.expected-changes.json` declares the 17 changes (3 task definitions + 3 execution
  policies, docs-db-admin, 10 creates for docs-cloud-setup; no ECS service while Testing is down).
- **[O] Bootstrap:** `testing_cd_task_roles` gains the two docs-cloud-setup roles, so Testing's
  automatic deployment may pass them to ECS. The live policy
  `munaxa-shared-deployer-nonprod-cd` needs the same two ARNs (session's auto mode blocked the
  change; owner decides). Without it, the next automatic Docs image update fails at PassRole.
- **[O] Step 3:** apply (owner Approve twice in GitHub); step 4 docs-db-admin at the next Testing start.

## Addendum, 18 Dec 18:20 UTC: applied

- **[V]** Live CD deployer policy `munaxa-shared-deployer-nonprod-cd` v4: the two docs-cloud-setup
  roles added to `CdPassTaskRolesOnly` (owner "Yes, add the two roles" on a card 13:30 UTC).
- **[V]** platform#505 merged; AWS Terraform nonprod apply
  [50351786990](https://github.com/munaxa/munaxa-platform/actions/runs/50351786990): plan matched
  the 17 declared changes, owner approved both steps, apply succeeded. Task definition
  `munaxa-nonprod-docs-cloud-setup:1` exists; no ECS service (Testing down).
- **[O] Left for the next Testing start** (aws-session up does not do it): run the `docs-db-admin`
  task once (CREATEDB + `edms_directory`), then a Control New customer with Work and Docs in the
  cloud to check both reach "done".
