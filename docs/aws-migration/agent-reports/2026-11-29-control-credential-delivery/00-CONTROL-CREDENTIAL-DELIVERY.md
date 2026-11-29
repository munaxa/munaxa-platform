# Control delivers licence credentials to AWS itself (29 Nov 2026)

**Status: DONE in the repositories, nothing applied, nothing deployed, nothing published.** Off by
default everywhere: merging changes no Terraform plan (bootstrap or stack, nonprod or prod) and no
running service. Testing was in use during this work (session until 13:30 UTC); nothing in AWS was
read or changed by this thread.

Asked by Tamer (29 Nov 2026, 09:17 and 09:21 UTC): when he clicks **Issue credential** in the
Control portal, Control should put the product's licence credential (`CONTROL_PLANE_TOKEN`) into
AWS by itself, instead of him copying it and pasting it into CloudShell with
`scripts/aws/owner/work-testing-secrets.sh` / `school-testing-secrets.sh` / `docs-testing-secrets.sh
replace-key CONTROL_PLANE_TOKEN`. Design agreed in the School Testing thread: one dedicated secret
per product deployment, Control may only write it, the product reads its token from it.

| Repository     | PR | What                                                                 |
| -------------- | -- | -------------------------------------------------------------------- |
| munaxa-control | [#20](https://github.com/munaxa/munaxa-control/pull/20) | Control writes the issued credential into the deployment's secret and never shows it |
| munaxa-platform | [#216](https://github.com/munaxa/munaxa-platform/pull/216) | Token secrets, Control's write-only IAM, Docs/Work/School task definitions, workload boundary, this report |

No product repository changes: Docs, Work and School still read the environment variable
`CONTROL_PLANE_TOKEN`; only where ECS takes it from changes.

## 1. How it works

1. Terraform creates, per listed product API, `munaxa-<env>/<service>-control-token`
   (`docs-api`, `work-api`, `school-api`), encrypted with the environment's data key, empty. Values
   are never Terraform's.
2. Control gets `CONTROL_CREDENTIAL_DELIVERY`: JSON `[{deployment, product, secretArn}]`, mapping
   the Control deployment name (Deployments page: `docs-nonprod`, `work-nonprod`, `school-nonprod`)
   to the full ARN of that product's secret.
3. Owner clicks **Issue credential** for, say, `school-nonprod`. Inside the issuing transaction,
   after the credential row is written, Control calls `secretsmanager:PutSecretValue` with
   `{"CONTROL_PLANE_TOKEN": "mxc_..."}` and the credential id as `ClientRequestToken`, so **the new
   secret version id equals the credential id** (traceable in the portal, the audit trail and
   CloudTrail). The portal shows "Credential stored in AWS secret munaxa-nonprod/school-api-control-token
   (version 1a2b3c4d)…"; the token itself is never returned, logged or stored in Control.
4. The product's task definition reads `CONTROL_PLANE_TOKEN` from that secret's **current version
   (no pin)**, so a new credential needs no re-pin PR and no apply: the product picks it up at its
   next start (every Testing `up`, or a service restart). Then the old credential is revoked.

Failure behaviour: if AWS refuses or does not answer, the transaction rolls back and **nothing is
issued** (`502 CREDENTIAL_DELIVERY_FAILED`); a target configured for another product than the
deployment's is refused (`409 DELIVERY_PRODUCT_MISMATCH`). Deployments without a target behave
exactly as before (token shown once), which keeps on-premises and local development unchanged.

## 2. Permissions (least privilege)

| Principal | Gets | Does not get |
| --------- | ---- | ------------ |
| Control task role (`control-api`) | `secretsmanager:PutSecretValue` on exactly the listed `-control-token` secret ARNs; `kms:GenerateDataKey` on the data key only with `kms:ViaService = secretsmanager.eu-central-1.amazonaws.com` and `kms:EncryptionContext:SecretARN` = those ARNs | `GetSecretValue`, `kms:Decrypt`, any bundle (`work-api`, `school-api`, `docs-api` with the database URLs), any other secret |
| Each product's execution role | `GetSecretValue` on its own token secret (as on its bundle) | another product's token secret |
| Workload boundary (nonprod) | Admits `PutSecretValue` on `munaxa-nonprod/*-control-token-??????` and `kms:GenerateDataKey` via Secrets Manager on own-tagged keys | No new read; prod boundary unchanged |

Verified against AWS documentation (Secrets Manager user guide, "Secret encryption and
decryption"): `PutSecretValue` with a customer managed key calls `kms:GenerateDataKey`; `Decrypt`
is only needed when a request reuses an existing version id with a different value, which Control
never does (a new credential id each time). So Control needs no `kms:Decrypt`. **[V]** (docs)

Residual risk, accepted by design: Control (or someone holding a Control operator account with
`control:credentials:manage`) can replace a product's token, which would make that product's
licence checks fail until a new credential is issued. It cannot read any token or any other secret.
Each write is audited in Control (`control.credential.issued` with `deliveredTo` and
`secretVersionId`) and in CloudTrail.

## 3. What changed

### munaxa-control

- `apps/api/src/catalogue/credential-delivery.ts` (new): target type, ARN parser, the Secrets
  Manager writer (`@aws-sdk/client-secrets-manager` 3.1152.0, loaded only when a target is
  configured; at most 2 attempts, 8 s timeout each).
- `config/environment.ts`: `CONTROL_CREDENTIAL_DELIVERY` (default `[]`), validated at startup: full
  Secrets Manager ARNs only, name must end in `-control-token` (so a bundle can never be named and
  overwritten), no duplicate deployment or secret.
- `catalogue.service.ts`: delivery inside the issuing transaction (timeout 20 s), product check,
  audit payload, `delivery` per deployment in `GET /admin/deployments`.
- Portal: success message names the secret and version; the deployment card says new credentials go
  straight to AWS; no copy field for those deployments.
- Docs: `docs/api.md`, `docs/operations/secrets.md`.
- Lockfile: one new package entry (same transitive versions as the existing `@aws-sdk/client-kms`).

### munaxa-platform

- `infra/aws/stack/control-credential-delivery.tf` (new) and variable `control_credential_delivery`
  (`map(string)`, service => Control deployment name, default `{}`; validated keys and names).
- `services.tf`: Control environment + task role statements; Work and School read
  `CONTROL_PLANE_TOKEN` from the token secret when listed. `docs.tf`: same for `docs-api` and
  `docs-provision` (and its execution role).
- `modules/service/outputs.tf`: `task_role_policy_json` output (for tests).
- `infra/aws/bootstrap`: `testing_control_credential_delivery` (default `false`) adds the two
  nonprod boundary statements.
- `infra/aws/README.md`: G4 note.

## 4. Checks run (this session, local)

| Check | Result |
| ----- | ------ |
| Control API: typecheck, eslint, prettier | pass |
| Control API tests (vitest, real PostgreSQL 16, runtime role `control_app`) | **107/107 pass** (102 before + 5 new e2e: delivered and never returned, AWS refusal issues nothing, product mismatch refused, no target unchanged, deployments list shows delivery; plus env parsing and SDK-call unit tests) |
| Control portal typecheck | not run locally (needs `@munaxa/ui` from GitHub Packages); CI runs it |
| `terraform test` stack (1.16.5, aws 6.67.0, mocked) | **132/132 pass** (127 before + 5 new) |
| `terraform test` bootstrap | **27/27 pass** (25 before + 2 new; existing "default plan unchanged" assertions still pass) |
| `terraform test` modules/service | 21/21 pass |
| Mutation check | adding `GetSecretValue` to Control or pinning the token to `AWSPREVIOUS` fails 3 assertions |
| `terraform fmt -check`, `validate` | pass |

## 5. Testing rollout (each step needs Tamer's yes; none is done)

Today's lesson applies: an apply while a session is up would plan services down and the intent
check refuses it, so these steps run with Testing **down**, and Testing stays untouched until
Tamer says the current session is over.

| # | Step | Who | Change |
| - | ---- | --- | ------ |
| R-1 | Merge the Control PR (automatic Testing image publishing then builds `control-api` from main) | Claude after yes | new Control image, nothing running changes |
| R-2 | Bootstrap plan + apply with `-var testing_control_credential_delivery=true` (root) | Claude prepares, owner runs or approves | **1 in-place update**: the nonprod workload boundary (2 statements added) |
| R-3 | One stack PR: `control_credential_delivery = { docs-api = "docs-nonprod", work-api = "work-nonprod", school-api = "school-nonprod" }`, Control image pin, expected-changes declaration; apply while down | Claude, owner clicks the apply gate | 3 secrets created; control-api task definition + task role policy; docs-api, docs-provision, work-api, school-api task definitions replaced |
| R-4 | Write the marked placeholder `pending-control-credential-<hex>` once into each new secret (not a credential), so the products can start | Claude via connector | 3 secret versions |
| R-5 | Next session: Tamer clicks Issue credential for `docs-nonprod`, `work-nonprod`, `school-nonprod` (no copying); Claude restarts the three product services and checks entitlements answer 200; Tamer revokes the old credentials | Tamer clicks, Claude checks | 3 secret versions, 3 service restarts |
| R-6 | Follow-up PR: bootstrap default `true` (as R-8 did for the session cleanup) | Claude | none |

The deployment names must match Control's Deployments page exactly. `docs-nonprod` exists; Tamer
was creating `school-nonprod` and `work-nonprod` today. R-3 is written against those names and
checked before the PR.

Production: nothing changes. The prod boundary has no delivery statement and `prod.tfvars` lists
no service; adding production is a later, separate decision.
