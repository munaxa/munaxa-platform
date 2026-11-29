# 02. Work Testing re-pin (29 Nov 2026)

Owner approval: 26 Nov 2026 12:40 UTC, "Yes, all Work Testing steps". Testing only.

## Why
- The Work credential: on 29 Nov the owner created the Control deployment `work-nonprod`, issued
  the credential `work-api` and stored it with `work-testing-secrets.sh replace-key
  CONTROL_PLANE_TOKEN`. New `munaxa-nonprod/work-api` version `54859853-5a73-45af-be2d-f84ccb3bfc29`
  (AWSCURRENT, created 09:03:13 UTC; `2364cb0a` is AWSPREVIOUS). Claude read only the version
  metadata.
- The operator's Work access. `bootstrap-tenant` binds organisation munaxa-group to one Work tenant
  (ADR-0080). It was bound to the synthetic loader account on 29 Nov (tenant
  `01a22667-9d61-7a50-9c60-f16f269f9e00`), so a second bootstrap for the operator account is
  refused, as designed. Two repository changes close the gap:
  - work#63 (60065ed): the loader takes `--admit-member <sub>` and, as org admin, admits the
    operator account to the tenant through `POST /api/v1/identity/members`.
  - identity#35 (ab390ae): `operator-cli role-assign` grants an existing account a defined,
    non-privileged role by account id. It is a dry run without `--apply`, takes a reference, goes
    through RoleAdministration (cache invalidated) and is audited as `authz.role.assigned`. The
    first route, `bootstrap-account.mjs` through identity-bootstrap (E-1 `operator-work-role`,
    platform#211), cannot start, because the `identity-operator` secret's resource policy denies
    reads outside its custody window. That is correct, and the task failed before any container
    ran.

## Pins
| Item | Value |
| --- | --- |
| `images.work_api` | `munaxa-work/api@sha256:3462ef5486a7e158b0c5188d8b483214e54c32b68a792b35b53bbf3770bf4f3d` (testing-60065ed) |
| `images.identity_api` | `munaxa-identity/api@sha256:979d5964d430fae9555f44e3a766dce17b3b82c211a81e10dd2eb8b889b0db30` (testing-ab390ae) |
| `secret_version_ids.work-api` | `54859853-5a73-45af-be2d-f84ccb3bfc29` |
| `dssl-exception.tf` | both digests added (D-SSL-2026-11, expiry 2026-12-01T00:00:00Z) |
| E-1 manifest + guard | Identity families on the new digest, db-admin on the new work-api version, new `role-assign-work-plan` / `role-assign-work` commands (role `work-testing-org-admin`, reference `work-testing-operator`) |

## Declared plan: 7 task definitions replaced
identity, identity-bootstrap, identity-probe, work-demo-account (Identity image); work-api,
work-demo-loader (Work image, work-api version); db-admin (WORK_APP_URL at the new work-api
version). No create, destroy, IAM, ECS service or ALB change. A mocked plan (main vs. branch,
no AWS call) gives exactly these 7 addresses. Local: stack tests 127/127, guard tests 65,
D-SSL tests 4, declaration valid.
