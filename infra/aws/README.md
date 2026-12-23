# Munaxa shared AWS hosting

Terraform for the shared AWS stack that hosts **Munaxa Identity, Control, Work, School and Docs**
in `eu-central-1`, per the shared AWS hosting ADR (draft, `/mnt/project-files/aws-next-phase/`).
Docs is recreated here (`stack/docs.tf`, where `hosts.docs` is set: Testing now). The Docs
Production stack (`munaxa-docs/infra/terraform`) is not managed here and stays until its
retirement is approved (G9). The interface every product follows is [CONTRACT.md](CONTRACT.md).

**Status (5 Nov 2026):** `bootstrap/` is applied (G2 on 31 Oct; re-applied on 5 Nov at `46dfbd9` and
at `6b8997a`, the second re-apply PARTIALLY VERIFIED). `stack/` has **never been applied**: G3 is not
authorized, and no Testing or Production workload resource is evidenced. No product image is in the
shared ECR repositories. Evidence: the old agent reports, in the Git history before 23 Dec 2026. Every step
below that creates, changes or deletes anything is an owner approval gate (G1 to G9).

**Access (21 Nov 2026):** AWS IAM Identity Center is the operator identity layer (named users, MFA,
the `MunaxaAdministrator`, `MunaxaEngineering` and `MunaxaReadOnly` permission sets; the Claude
connector on `MunaxaReadOnly`); root is break-glass only; GitHub reaches AWS by OIDC only. Munaxa
Identity stays the application sign-in. Cloudflare Access is optional and not needed for any
deployment. Design and procedure: [OPERATOR-ACCESS.md](OPERATOR-ACCESS.md) (nothing created in AWS
yet; owner steps O-IAM-1 to O-IAM-6). Until those are done, the 8 Nov development method in
[ACCESS-POLICY.md](ACCESS-POLICY.md) remains the working way in.

## Layout

| Path                     | What                                                                                           | Applied by                                 |
| ------------------------ | ---------------------------------------------------------------------------------------------- | ------------------------------------------ |
| `bootstrap/`             | State bucket and key, ECR repositories, workload boundary, a deployer and a CI role per environment, image publishers | Root, in AWS CloudShell (as Docs' bootstrap) |
| `bootstrap/maps.tf`      | Munaxa's own map: private bucket, CloudFront (`maps.munaxa.com`), certificate, refresh publisher; off until `maps_enabled` ([../maps/README.md](../maps/README.md)) | Root, in AWS CloudShell                    |
| `stack/`                 | One environment: network, RDS, keys, secret bundles, cluster, ALB, services, operator tasks    | GitHub Actions (`aws-terraform.yml`)       |
| `stack/envs/<env>.*`     | `nonprod` (on-demand Testing) and `prod`: variables, backend key, declared intent              |                                            |
| `modules/service/`       | One ECS Fargate service or run-only task, with its roles, security group and routing; its own mocked tests in `tests/` | CI, on every PR |
| `modules/secret-key-ephemeral/` | One JSON key of one pinned secret version as an ephemeral value (the Identity cache's AUTH token) |                                  |
| `stack/identity-cache.tf` | Production Identity's shared ElastiCache for Valkey (only with `identity_cache`)               | GitHub Actions, production only            |
| `stack/scripts/`         | `db-bootstrap.sh`, the db-admin task's script (databases and roles per product)                |                                            |
| `stack/tests/`           | Plan-only tests with a mocked provider (`terraform test`)                                      | CI, on every PR                            |

## Architecture

```text
                          Cloudflare DNS (CNAMEs, DNS only)          operator network only
                                         │                                     │
        ┌────────────────────────────────▼─────────────────────────────────────▼──────────┐
        │ ALB  munaxa-<env>   HTTPS (TLS 1.2+), HTTP→HTTPS, default 404                       │
        │  id.*          ─────────────────────────────────────────► identity  (Testing: + Valkey sidecar)
        │  work.*        /api/auth/* ► identity · /api/v1/*, GET /health/ready ► work-api      │
        │                /* ► work-admin                                                       │
        │  school.*      /api/v1/* ► school-api · /* ► school-admin                               │
        │  control-api.* /api/v1/{products,licensing}/*, /health/* ► control-api · rest ► 403  │
        │  docs.*        /api/v1/preview/stream* ► docs-api (+ Redis) · /* ► docs-web          │
        │  operator.*    from operator_cidrs: /api/auth/* ► identity · /* ► control-portal     │
        │                anyone else ► 403                                                     │
        └──────────────────────────────────────────────────────────────────────────────────────┘
          public subnets (2 AZ), tasks with public IPv4, no NAT, S3 gateway endpoint (ECR layers)
              │ 5432, from each service's own security group only
        ┌─────▼──────────────────────────┐   private names (Cloud Map): control-api.<env>.munaxa.internal
        │ RDS PostgreSQL 16 db.t4g.micro │   (portal → admin API), work-api.<env>.munaxa.internal
        │ databases: identity, control,  │   (Work admin → API)
        │ work, school; owner + app role │
        │ each; isolated subnets         │   KMS: data key (RDS, bundles, logs); Control licence
        └────────────────────────────────┘   key ECC_NIST_P256 SIGN_VERIFY (Control ADR-0008)
```

**Dependency order:** Identity (issuer) → Control API (licence source; verifies Identity tokens) →
Control portal → Work and School (both need Control for `LICENSING_MODE=CONTROL_PLANE`; Work needs
Identity for every authenticated route) → Docs (its own stack; needs Control and docs#164's TLS fix).

**Operator access (21 Nov 2026, AWS-native):** the Testing operator host `operator-test.munaxa.com`
(Control portal, Identity sign-in) is a DNS-only record like the others. The ALB forwards it only
from the operator's source ranges (`OPERATOR_CIDRS` environment variable of `aws-nonprod-session`,
never committed) and answers 403 to everyone else; Control requires Identity MFA and the subject
allow-list. [OPERATOR-ACCESS.md](OPERATOR-ACCESS.md) §5. Cloudflare Access is an optional extra layer
([cloudflare-access.md](cloudflare-access.md)).

**Cloudflare in front (optional, off):** `cloudflare_front` lets the ALB take connections from
Cloudflare's ranges only, once the public hosts are proxied (orange cloud), and makes the apps count
Cloudflare as a second proxy. Owner steps and the Testing certificate caveat:
[cloudflare-front.md](cloudflare-front.md).

**Isolation:** one database, one owner role and one runtime role per product; `CONNECT` revoked from
`PUBLIC`; a secret bundle per service and per migration job; each execution role reads only its own
bundle. Runtime roles are `NOBYPASSRLS`, so each product's RLS policies apply.

## Approval gates

| Gate | Action                                                                                    | Who / where                       | Reversible                          |
| ---- | ----------------------------------------------------------------------------------------- | --------------------------------- | ----------------------------------- |
| G1   | Decide the account (`account_id`), hostnames, Control ADR-0008 (KMS) and operator access | Owner                             | Yes, before G2                      |
| G2   | Apply `bootstrap/` in CloudShell; set repository variables                               | Owner as root                     | Yes (destroy; ECR must be empty)    |
| G3   | First apply of `stack/` nonprod persistent layer (VPC, RDS, keys, bundles, cluster)      | Owner approves `aws-nonprod`      | Yes; RDS keeps a final snapshot     |
| G4   | Write secret values into the bundles; pin `secret_version_ids`                           | Owner in the console              | Rotate                              |
| G5   | Publish images (tag `image/<sha>`, `image-release` approval) and set digests by PR       | Owner                             | Yes, previous digest                |
| G6   | DNS: certificate validation records and CNAMEs in Cloudflare                             | Owner                             | Yes                                 |
| G7   | Testing session up; db-admin; migrations; smoke tests                                    | Owner dispatches                  | Session down                        |
| G8   | Production: the same as G3 to G7 for `prod`                                              | Owner approves `aws-prod`         | Previous digest; database restore   |
| G9   | Retire Render, Supabase and the old Docs stack                                           | Owner, one by one                 | **No**                              |

## Identity's security-state store

Identity keeps rate limits, lockouts, MFA challenges and attempts, TOTP replay markers,
reauthentication markers and the permission cache in one Redis-protocol store. Which store is chosen
by inputs, and `stack/variables.tf` refuses every other combination:

| | Testing (`nonprod`) | Production (`prod`) |
| --- | --- | --- |
| Store | Valkey sidecar in the task (`valkey_image`), 127.0.0.1 only, no port mapping, password, `noeviction`, no persistence | `identity_cache`: ElastiCache for Valkey 8.1, node-based, cluster mode disabled |
| Identity tasks | exactly one (`desired_counts.identity <= 1`) | several (2 in `prod.tfvars`) |
| Deployment | 0 % minimum healthy, 100 % maximum: the old task stops before the new one starts | ECS defaults (100 % / 200 %): overlapping tasks share the one store |
| `REDIS_URL` (bundle) | `redis://:<password>@127.0.0.1:6379` | `rediss://:<token>@<primary endpoint>:6379` (output `identity_cache`) |
| Refused | `identity_cache`, two tasks | `valkey_image` (even with services off), an Identity image without `identity_cache` |

### Identity in Testing: deployments

With 0 % / 100 % a deployment (new image, new bundle pin, a forced new deployment) takes the running
Identity task out of service before a new one can serve. **Expect about one to two minutes without
Identity** per deployment: ECS deregisters the task from the target group (deregistration delay
15 s, then SIGTERM), starts the new task (image pull, Valkey healthy, Identity's own health check)
and the ALB needs two healthy checks 15 s apart. Sign-in, token refresh and Work's `/api/auth/*`
answer 502/503 meanwhile; sessions and refresh tokens are in PostgreSQL and survive; the sidecar's
state (counters, lockouts, pending MFA challenges, replay markers) starts empty, as on any
replacement. The circuit breaker rolls a failed deployment back, also stop-first; with one task it
fails a deployment after 3 failed task starts, so Identity can be down for several minutes before
the rollback task serves.

**What 0 % / 100 % guarantees, and what it does not** (AWS documentation, report
`2026-11-12-phase-c-d-preparation/04`). `maximumPercent` bounds the tasks in the RUNNING or PENDING
state. A task being stopped is DEACTIVATING (the target-group deregistration) and then STOPPING
(SIGTERM). The documentation does not say whether those count, so **a new task may start while the
old one is still draining**, and for up to the deregistration delay plus the stop two tasks with two
stores can exist. What does hold: the ALB sends no new request to a deregistering target, and none to
a new target before it passes its health check, so at most one store receives new requests at any
time; a request already in flight on the old task can still finish there. That relies on the ALB
being the only way to the task: `single_task_store` therefore refuses a service-discovery name,
private callers and extra security groups (`modules/service/variables.tf`). Whether the draining task counts is observed in a
Testing session with a forced deployment (ECS events); see the Testing runbook in that report.

### Identity cache: AUTH token

The token is the `REDIS_PASSWORD` key of the `munaxa-prod/identity` bundle. Terraform reads it
through `modules/secret-key-ephemeral` (an ephemeral resource) into the write-only `auth_token_wo`,
so it is in no variable, plan file, state or log. The read names `secret_version_ids.identity`
(required by validation), and the token must be 32 to 128 characters of `[A-Za-z0-9-]` (what
both ElastiCache's API reference and its AUTH guide accept, and URL-safe, so `REDIS_URL` needs no
encoding); the plan stops otherwise, without quoting the bundle.

1. The operator writes a bundle version with `REDIS_PASSWORD` and pins it in `secret_version_ids.identity`.
2. A reviewed PR sets `identity_cache` in `prod.tfvars` (`auth_token_version = 1`); the apply creates the cache.
3. The operator writes the next bundle version adding `REDIS_URL` with the `identity_cache.primary_endpoint`
   output and the same password, and pins it. `auth_token_version` stays the same, so the cache's token does not change.

Rotation: a new bundle version with a new `REDIS_PASSWORD` and `REDIS_URL`; bump `auth_token_version`
with `auth_token_update_strategy = "ROTATE"` (both tokens accepted); roll Identity onto the new
version; bump again with `"SET"` to drop the old token. After `SET`, older task definition revisions
hold the old token, so a rollback to one fails closed (503) instead of using the cache.

**Permissions the production plan and apply roles will need** (deployment-IAM stage, owner
authorization; nothing here changes IAM): `elasticache:CreateReplicationGroup`,
`ModifyReplicationGroup`, `DeleteReplicationGroup`, `DescribeReplicationGroups`, `DescribeCacheClusters`,
`Create/Modify/Delete/DescribeCacheParameterGroups` and `DescribeCacheParameters`,
`Create/Modify/Delete/DescribeCacheSubnetGroups`, `AddTagsToResource`, `ListTagsForResource`,
`RemoveTagsFromResource`; `iam:CreateServiceLinkedRole` for `elasticache.amazonaws.com`;
`kms:CreateGrant` and `kms:DescribeKey` on the data key;
`sns:CreateTopic`, `SetTopicAttributes`, `GetTopicAttributes`, `DeleteTopic`, `TagResource`;
`cloudwatch:PutMetricAlarm`, `DescribeAlarms`, `DeleteAlarms`, `TagResource`,
`ListTagsForResource`; and, **for both the plan and the apply role** (the ephemeral read runs while
planning too), `secretsmanager:GetSecretValue` on `munaxa-prod/identity` with `kms:Decrypt` on the
data key via Secrets Manager. The exact list is verified against the service authorization reference
when the deployer policy is written.

That last grant is not a small widening. The deployer policy (`bootstrap/iam.tf`) carries an explicit
Deny, `NoSecretValuesNoUsersNoKeys`, on `secretsmanager:GetSecretValue` for every resource, and an
explicit Deny wins over any Allow: until it changes, every production plan with `identity_cache` set
fails AccessDenied in the ephemeral read. The change is a deliberate, narrow exception to the
"deployers never read secret values" guardrail: only `munaxa-prod/identity`, only the production
plan and apply roles, owner decision at the deployment-IAM stage. If the owner declines it, the
alternative is a token Terraform never reads (the operator sets it on the cache with
`ModifyReplicationGroup` and Terraform ignores it), recorded as a separate design change.

`auth_token_update_strategy` defaults to `ROTATE` so a first change never cuts off running tasks.
A rotation is finished only by the second, `SET`, apply: until then the old token stays valid. The
Phase E checklist carries that step.

No engine log is delivered: Valkey's slow log records command arguments, values included, and
Identity's values hold MFA and session state.

## Runbook

### G2. Bootstrap (root, CloudShell)

1. Check out the reviewed commit in CloudShell. In `bootstrap/backend.tf`, comment out the backend
   block for the first apply.
2. `terraform init && terraform plan` and read the plan: 49 resources to add (the bucket, a key, 11
   ECR repositories with lifecycle policies, 1 policy, 8 roles and their inline policies (a CI role and a deployer for each of nonprod and prod, and four image publishers), and the
   account budget and a Testing budget on the `Environment = nonprod` tag, both alerting admin@ and alert@munaxa.com). Nothing else. Then
   `terraform apply`. The Docs ECR repositories are the Docs bootstrap's and are not created here.
3. Restore the backend block and run `terraform init -migrate-state`.

   A bootstrap that is already applied is updated the same way (plan, read, apply as root). The
   Docs and storage change needs it before `stack/` can create the buckets: the boundary admits the
   stack's own `munaxa-<env>-*` buckets and pulls from `munaxa-docs/*`, and the deployer may
   configure those buckets.
4. In GitHub, **first** create the environments below with their protection rules (a job that
   names an environment that does not exist creates it unprotected, and the session schedule
   starts as soon as `AWS_CI_ROLE_ARN` is set). Then set `AWS_CI_ROLE_ARN` and
   `AWS_DEPLOYER_ROLE_ARN` on `munaxa-platform` from the
   `ci_role_arns` and `deployer_role_arns` outputs: the `nonprod` pair as repository variables
   (`aws-session.yml` reads them before its job starts), and the `prod` pair as variables of the
   `aws-prod` environment, which override the repository's for prod jobs. A prod job that finds the
   nonprod role is refused by its trust, so a missing override fails closed (R-17). Set
   `AWS_IMAGE_PUBLISHER_ROLE_ARN` on each product repository. They are role names, not
   credentials. Create the environments `aws-nonprod` and `aws-prod` (required reviewer: owner,
   `main` only), `aws-nonprod-session` (`main` only) and, in each product repository,
   `image-release` (required reviewer, `image/*` tags only).

### G3. The persistent layer

1. In a PR, declare the first apply in `stack/envs/nonprod.expected-changes.json` (every address the
   plan creates; run `aws-terraform.yml` with `plan` first to list them).
2. Dispatch `aws-terraform.yml` with `nonprod` / `apply`, read the plan, approve it, approve the apply.
3. The ALB does not exist yet (`edge_enabled = false`). The certificate is requested: add the
   `certificate_validation_records` output to Cloudflare as **DNS only** records (G6).

### G4. Secret values (owner, console or CloudShell)

Never in git, Terraform, a workflow log or a chat. For each bundle in the `secret_bundles` output,
write one JSON secret version with the keys listed in `stack/data.tf`.

- **Database URLs:** generate two passwords per product (`openssl rand -hex 32`; hex only, as
  `db-bootstrap.sh` requires). Runtime URL in `<env>/<product>` (`DATABASE_URL`), owner URL in
  `<env>/<product>-migrate` (`DATABASE_MIGRATION_URL`), both
  `postgresql://<role>:<password>@<database_endpoint>:5432/<database>?sslmode=require`. The host
  must be the `database_endpoint` DNS name exactly, never an IP address or another alias:
  node-postgres (Work's API, Work's and Identity's bootstrap scripts) reads `require` as
  `verify-full` and checks the certificate's host name. Role names:
  `identity_owner`/`identity_app`, `control_owner`/`control_app`, `work_owner`/`work_app`,
  `school_owner`/`munaxa_app` (the names each product's migrations grant to).
- **Identity:** `IDENTITY_SIGNING_PRIVATE_KEY` (`pnpm keys:generate` in munaxa-identity; keep the
  existing staging key only if Work tokens signed by it must keep verifying, which nothing needs
  in Testing), `IDENTITY_SIGNING_SECRET`, `REDIS_PASSWORD` and `REDIS_URL`
  (`redis://:<password>@127.0.0.1:6379`). Its public half goes into `identity_public_keys`.
- **Identity, hardened images only (AW-01):** an Identity image built from munaxa-identity main
  after the security hardening (identity#7 to #14) refuses to start without `MFA_ENCRYPTION_KEYS`
  in the bundle: its own key ring, `kid=key` with 32 random bytes per entry in base64url, generated
  where it is stored and never the signing key or `IDENTITY_SIGNING_SECRET` (munaxa-identity
  `docs/runbooks/mfa.md`). Adding it creates a new bundle version: that version is the existing
  JSON plus this one key, every other value unchanged (a fresh `put-secret-value` replaces the whole
  JSON; a new `IDENTITY_SIGNING_SECRET` would invalidate every refresh token, a dropped key stops
  the task). `secret_version_ids.identity` then moves to that version in the same PR that sets
  `identity_security_config` (the key's kid, an explicit `mfa_policy`) and pins the hardened image.
  The same pin is used by the Valkey sidecar and by `db-admin` (`ops.tf`), so that PR's
  `envs/nonprod.expected-changes.json` also declares the `db_admin` task definition change. Its migration `20261111130000_identity_mfa`
  runs before the new image starts. Release `5277d71` keeps `identity_security_config` unset.
- **Work:** `PII_MATCH_SECRET` (not the development default), `CONTROL_PLANE_TOKEN` (G7 step 4).
- **`CONTROL_PLANE_TOKEN` before the first start:** ECS refuses to start a task whose bundle lacks a
  key it injects, and Work and School refuse a token under 20 characters, Docs under 32. Until G7
  step 4 issues the real `mxc_` credentials, write a placeholder of at least 32 random characters
  (`openssl rand -hex 16`) or keep those services at `desired_counts = 0`. Licence checks fail
  with the placeholder, which is the expected state until step 4.
- **`CONTROL_PLANE_TOKEN` delivered by Control (`control_credential_delivery`):** instead of the
  copy-and-paste `replace-key CONTROL_PLANE_TOKEN` below, list a product API with its Control
  deployment name (`{ school-api = "school-nonprod" }`). It then reads the token from its own
  `<env>/<service>-control-token` secret (current version, no pin), and "Issue credential" in the
  Control portal writes the new credential there; nobody sees or copies it. Control may only add
  versions to those secrets, never read them (`stack/control-credential-delivery.tf`); the
  workload boundary must admit it first (`bootstrap` `-var testing_control_credential_delivery=true`).
  The secret needs a first version before the product's first start after the apply (issue the
  credential, or write the marked placeholder once). A new credential takes effect at the product's
  next start; revoke the old one after that.
- **School:** `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET` (different), `CONTROL_PLANE_TOKEN`,
  `RESEND_API_KEY` (sending access only).
- **Docs (Testing):** the three bundles `docs-operator`, `docs-migrate` and `docs-api` are filled by the
  owner in CloudShell with `scripts/aws/owner/docs-testing-secrets.sh bundles`, which generates every
  credential inside the script, derives `DATABASE_URL`, `DATABASE_MIGRATION_URL`, `REDIS_URL` and the
  one-tenant `TENANT_CATALOGUE` from them (so the app password in `DATABASE_URL` and in
  `docs-operator` cannot drift), and prints only version ids and the tenant id. `CONTROL_PLANE_TOKEN`
  starts as a marked placeholder until G7 step 4 (`replace-key CONTROL_PLANE_TOKEN`); an empty Resend
  answer stores a marked placeholder too (Docs then starts, but mail fails until `replace-key
  MAIL_RESEND_API_KEY`). The one-run `docs-provision/<slug>` secret: `provision-create`, then
  `provision-delete` after the run. Offline tests: `scripts/aws/owner/test/`.
- **Control (Testing):** `control-migrate` (`DATABASE_MIGRATION_URL`, `control_owner`) and
  `control-api` (`DATABASE_URL`, `control_app`) are filled by the owner in CloudShell with
  `scripts/aws/owner/control-testing-secrets.sh bundles`, which generates both hex passwords inside
  the script and prints only the two version ids. Then add `control` to `db_bootstrap_products` and
  pin both bundles in the same PR, so db-admin creates the `control` database and roles.
- **Work (Testing):** `work-migrate` (`DATABASE_MIGRATION_URL`, `work_owner`) and `work-api`
  (`DATABASE_URL` as `work_app`, `PII_MATCH_SECRET`, `CONTROL_PLANE_TOKEN`) are filled by the owner in
  CloudShell with `/bin/bash -p ./work-testing-secrets.sh bundles` (`scripts/aws/owner/`; type `FILL`),
  which generates both hex passwords and `PII_MATCH_SECRET` (64 base64url characters, never Work's
  development default) inside the script and asks for `CONTROL_PLANE_TOKEN` with hidden input: the
  `mxc_` credential Control issued for Work, or Enter for a marked placeholder (Work starts, licence
  checks fail) until `replace-key CONTROL_PLANE_TOKEN` (type `REPLACE`), which writes one new
  `work-api` version with only that key changed. `PII_MATCH_SECRET` is never replaced: rotating it
  invalidates Work's stored duplicate-match digests. `status` shows versions and whether the token
  is `mxc` or `placeholder`. It prints only version ids; pin them as `secret_version_ids.work-migrate`
  and `secret_version_ids.work-api` and add `work` to `db_bootstrap_products` in the same PR, so
  db-admin creates the `work` database and roles. After a `replace-key`, move only the `work-api` pin.
- Then pin each bundle with `secret_version_ids` in a PR.

### G5. Images

Each product repository's `Publish images to ECR` workflow builds from a tag `image/<40-hex sha>`
on `main`, in the `image-release` environment, and pushes to `munaxa-<product>/<image>`. A PR sets
the digests in `stack/envs/<env>.tfvars` (`images`), with `valkey_image` and `postgres_image` from
`public.ecr.aws` by digest.

### G6. DNS

Within 72 hours of G3, add the `certificate_validation_records` output to Cloudflare as DNS only
records. On the first session, add a CNAME from each host to `alb_dns_name` (DNS only), the
operator host included (DNS only, so the ALB sees the operator's address; OPERATOR-ACCESS.md §5).

### G7. A Testing session

0. First session only, before step 1 (Control refuses to start without these, and Terraform
   refuses a session that runs `control-api` above zero tasks until they are set):
   a. Merge the image digests with `services_enabled = false`, **together with** a hardened
      Identity with an MFA policy (`identity_security_config.mfa_policy` `privileged` listing the
      Control operator role, or `all`; Terraform refuses any Control image without it unless the
      optional `operator_access` is set), `valkey_image`,
      `identity_signing_kid` and `identity_public_keys` (G4), and `desired_counts` 0 for
      `control-api` and `control-portal`, and apply (G3 workflow). This creates the Control licence
      key (`control_licence_key_arn`) without starting any task.
   b. In CloudShell read its public half (`aws kms get-public-key`, DER to PEM) and set
      `control_licence_public_key` and `control_licence_kid` by PR.
   c. `control_operator_organisation_id` and `control_operator_subjects` come from Identity's
      steps 1 to 3 (step 3 below), so the first session runs `control-api` and `control-portal`
      at `desired_counts` 0 until they are set by PR.

   **Every configuration PR needs its own apply with services off.** Image digests,
   `secret_version_ids`, `identity_*`, `control_licence_*` and `control_operator_*` all change an
   `aws_ecs_task_definition`, and the session workflow refuses any change outside the load
   balancer, certificate validation, ECS services and service discovery. So each such PR is merged,
   then applied through `aws-terraform.yml` (`plan`, read, `apply`) with an updated
   `envs/nonprod.expected-changes.json`, while the session is down; only then dispatch `up`.
1. Dispatch `aws-session.yml` → `up`. The ALB, listeners and services come up; the database starts.
2. Add CNAMEs in Cloudflare from each host to `alb_dns_name` (DNS only), first session only.
3. Run the db-admin task, then the migrations, in order. The families the E-1 guard
   `scripts/aws/connector/e1-task-guard.py` covers (`db-admin`, `identity-migrate`,
   `identity-bootstrap`, `identity-probe`, `identity`, and `work-migrate` with Work's first-tenant
   bootstrap, MW-005) are started only through E-1, never by a direct `RunTask` or
   `aws ecs run-task`, for any product. Work's migration family stays `pending` in
   `envs/nonprod.stage-e-tasks.json` (E-1 refuses it with `FAMILY_PENDING`) until the pin PR sets
   its image digest and secret version there and in `nonprod.tfvars`; Work's migration is then E-1
   `COMMAND` `default`, and its first tenant is `bootstrap-tenant-dry-run` followed by
   `bootstrap-tenant`, with `PLATFORM_USER_ID` (the operator's Identity `sub`), `ORGANISATION_ID`
   and `CONFIRM_ORGANISATION_ID` (the Identity organisation id, checked in Identity, typed twice);
   the issuer is pinned (munaxa-work `deploy/aws/README.md`, "The first tenant on a fresh
   database"). `aws ecs run-task` is used only for the
   families E-1 does not cover yet (`control-migrate`, `school-migrate`,
   `school-bootstrap`), using the
   `run_task_network` output (one at a time; each must exit 0):
   `db-admin` (with `db_bootstrap_products` set), `identity-migrate`, `control-migrate`,
   Work's migration (through E-1), `school-migrate`; `school-bootstrap` after `school-migrate` (School's seeds
   and first platform owner; db_admin's network; one-run secret `munaxa-nonprod/school-bootstrap`
   with `PLATFORM_OWNER_EMAIL` and `PLATFORM_OWNER_PASSWORD`, both non-empty, deleted after the
   run; School requires 8 or more characters with an upper-case letter, a lower-case letter and a
   digit, but generate a long one, at least 24 characters, e.g. `openssl rand -base64 24`, never a
   memorable one, because the account is the platform owner; the script never logs the password;
   the seeds have never run from this exact image, so treat the first run as their check and read
   its log before going on);
   `identity-bootstrap` after `identity-migrate` (db_admin's
   network; the owner creates `munaxa-nonprod/identity-bootstrap` with the operator's email and
   password first and deletes it after Identity's steps 1 to 3, which override only the command;
   before deleting it, run the task once more per Work organisation with the command
   `node scripts/seed-work-roles.mjs --organisation <slug>` (the task injects that secret on every
   run), or Work members get 403 (the `work-staging-*` roles are seeded only with
   `--staging-roles --environment staging`, never in a customer organisation); give each Work user a `work:*` role with
   `node scripts/bootstrap-account.mjs --role <role>` (seeding defines roles, it assigns none);
   then restart `identity`, which caches role definitions; Work's role administration screen
   answers `work.role_administration_unavailable` until the owner creates Work's product
   credential, see the steps at the top of `stack/work-grant-transport.tf`); Work's first tenant through E-1 as
   above, and the tenant id it prints linked in Control as the customer's `tenantRef` with a
   subscription;
   then Docs: `docs-db-admin` (db-admin's network; its cluster
   roles, `edms_backup` and the tenant database; `edms_owner`'s password comes from the
   `docs-migrate` bundle's `DATABASE_MIGRATION_URL`, the one copy of it, so write that bundle first
   (CONTRACT.md, L-5); it stops if `edms_backup` could reach a non-Docs database), then `docs-migrate` (its own security group; exit code 0 required, read from
   `aws ecs describe-tasks`; the `munaxa-docs/migrate` digest from the same release as
   `images.docs_api`), then `docs-provision` (docs-api's security group, after the owner creates
   `munaxa-nonprod/docs-provision/<slug>` and before deleting it). The `docs-api` service stays off
   (`services_enabled = false` or `desired_counts["docs-api"] = 0`) until these three have passed; on
   later releases apply a change that pins only `images.docs_migrate`, run `docs-migrate` and
   require exit 0, then pin `images.docs_api` in a second apply (munaxa-docs `docs/operations/deployment.md` §2a). They create clean databases and
   apply the full migration history; no data is copied from Supabase, Render or Docs Production.
4. Control (the licence key's public half is already set, step 0). In the operator portal create the
   deployments for Work, School and Docs, issue one credential each, and write it as
   `CONTROL_PLANE_TOKEN` in that product's bundle (Docs Testing: `munaxa-nonprod/docs-api`).
5. Smoke: `id.*/api/auth/health/ready`; `work.*/health/ready` (GET only, answered by work-api);
   `control-api.*/health/ready` and `/api/v1/licensing/public-keys`; `/api/v1/admin/*` on
   control-api answers 403; the operator host answers 403 from any address outside `OPERATOR_CIDRS` and, from the operator's address,
   sends to Identity sign-in with MFA (with the optional `operator_access` set, Access decides,
   not `operator_cidrs`); sign in on `work.*`; School login; a product's
   entitlement request with its credential; logs show no `Entitlements could not be confirmed`.
6. Dispatch `aws-session.yml` → `down`. Do not rely on the schedule: the crons are 19:17 and
   01:47 UTC, but from 30 Oct to 5 Nov GitHub started only one scheduled run a night, up to about
   5.5 hours late. The AWS backstop at 21:00 UTC is the reliable shutdown once it is enabled; finish
   sessions before 19:00 UTC.


### Rollback

| What failed                | Do                                                                                           |
| -------------------------- | -------------------------------------------------------------------------------------------- |
| A new image                | ECS's circuit breaker rolls the service back by itself; then revert the digest PR and apply |
| A migration                | Migrations are additive; fix forward. In Testing, drop and re-create the database (db-admin) |
| Production data            | Restore RDS to a point in time (35 days) into a new instance; switch the URLs                |
| The edge                   | `edge_enabled = false` removes the ALB; DNS still points at the old hosting until G9         |
| Licensing                  | Never relax `LICENSING_MODE` in production; fix the token or Control and redeploy            |

Old hosting (Render, Supabase) stays untouched until G9, so it is the rollback path during the
migration if it is still live.

## Cost (eu-central-1, on-demand prices)

See the migration report for the evidence and the price sources. In brief:

- **Testing, idle:** RDS stopped (20 GB gp3, about US$2.70), KMS 2 keys here plus the state key
  (US$3), 10 bundles plus the RDS master secret (US$4.40), private namespace US$0.50, ECR, logs
  and empty buckets under US$1: **about US$11 to 12 a month** (re-checked 5 Nov 2026, below).
- **Testing, per session hour, every service including Docs (one task each):** Fargate 3 vCPU and
  9 GB about US$0.19, ALB about US$0.035 with LCUs, 12 public IPv4 (10 tasks, 2 ALB) US$0.06, RDS
  micro about US$0.02: **about US$0.30 an hour**, so about 130 session-hours a month fit in US$50
  with the idle cost. Re-checked on 5 Nov 2026 against the AWS Price List files for eu-central-1
  (Fargate US$0.04656 per vCPU-hour and US$0.00511 per GB-hour, ALB US$0.027 an hour, RDS
  `db.t4g.micro` US$0.019 an hour, gp3 US$0.137 per GB-month, secrets US$0.40, keys US$1,
  public IPv4 US$0.005 an hour); details in
  report `2026-11-05-testing-readiness/03` §10 (Git history before 23 Dec 2026). The earlier figures were from memory.
- **The account, not just Testing:** Docs Production's idle stack was retired on 4 Nov 2026 (G9 for
  Docs; only its bootstrap and a final snapshot remain). Before that retirement, its idle stack (about US$48 a month) meant the account's US$50 budget (bootstrap) was reached before any Testing session.
- **Production, always on:** about **US$170 a month** with one task per service, about **US$230**
  with two of each API (`prod.tfvars`). Public IPv4 is a quarter of it (US$3.65 per task per
  month). Not within US$50; the production forecast is separate (owner decision of 29 Oct).
- **Production Identity cache (`identity_cache`, when set):** one `cache.t4g.micro` Valkey node about
  US$10.5 a month, about US$21 with the Multi-AZ replica, plus alarms about US$0.40 (estimates from
  a third-party price index; report 2026-11-12-identity-shared-valkey-platform-release, 01 section 7.13).

## Validation

`terraform fmt -check`, `terraform validate` (both roots) and `terraform test` (mocked AWS provider:
the stack, the bootstrap and `modules/service`) pass locally; CI runs them and `shellcheck` on every PR. `tflint` and
`actionlint` last ran locally on #24. `db-bootstrap.sh` was
run against PostgreSQL 16. Real nonprod plans ran on 4 and 5 Nov (runs 41887322394 and
41977870108: 64 creates each); none was applied.
