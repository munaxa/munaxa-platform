# Testing rollout of Control credential delivery (29 Nov 2026)

Owner approval: Tamer, decision card 11:43 UTC "Yes, set it up after 4:30 PM", then 11:44 UTC
"Its already over" (Testing was already down: 0 ECS services, 0 tasks, no load balancer, database
`munaxa-nonprod-pg` stopped, checked by the root connector at 11:45 UTC).

| # | Step | State |
| - | ---- | ----- |
| R-1 | munaxa-control#20 merged as `5c88e86`; Testing images published 11:54-11:56 UTC (`testing-5c88e86`: api `sha256:77607fbf...`, portal `sha256:21f11652...`, migrate `sha256:ec063585...`, the migrate image is not pinned) | **DONE** |
| R-2 | Nonprod workload boundary `munaxa-shared/munaxa-shared-workload-boundary`: root connector `CreatePolicyVersion` **v5** (default), = v4 plus `ControlTokenDelivery` and `ControlTokenDeliveryEncrypt`, inserted after `TestingBackstop` exactly as `infra/aws/bootstrap/iam.tf` renders them with the flag on. Read back: every other statement identical to v4, same order. v1-v4 kept. | **DONE** (11:47 UTC) |
| R-6 | `testing_control_credential_delivery` default `true` (this PR), so a root bootstrap plan matches v5 and does not remove the statements; bootstrap tests 27/27 | in this PR |
| R-3 | `control_credential_delivery = { docs-api = "docs-nonprod", work-api = "work-nonprod", school-api = "school-nonprod" }`, Control api + portal pinned to 5c88e86 (listed in `dssl-exception.tf`), declaration extended (below). Applied in ONE combined nonprod apply with the School/Work and SSO re-pins (School thread dispatches; owner approves the `aws-nonprod` gate) | in this PR, apply pending |
| R-4 | Marked placeholder `pending-control-credential-<hex>` written once into each new token secret, so the products start before their first delivered credential | after the apply |
| R-5 | Next session: owner clicks Issue credential for `docs-nonprod`, `work-nonprod`, `school-nonprod`; product services restarted; entitlements answer 200; old credentials revoked | next session |

Why R-2 was a connector call and not a CloudShell `terraform apply`: the owner asked not to run
technical steps; the root connector is the approved development access. The resulting document is
exactly what the bootstrap root renders with the flag on, so with R-6's default the next root
bootstrap plan shows no change for this policy (Terraform compares the policy document
semantically after refresh).

## Declaration added to `envs/nonprod.expected-changes.json`

Kept: the 9 task definitions of the Work/School re-pin. Added (12):

- create: `aws_secretsmanager_secret.control_token["docs-api"|"school-api"|"work-api"]`
- update: `module.control_api[0].aws_iam_role_policy.task[0]` (PutSecretValue + GenerateDataKey),
  `module.docs_api[0]`, `module.work_api[0]`, `module.school_api[0]` `.aws_iam_role_policy.execution`
  and `aws_iam_role_policy.docs_provision_execution[0]` (GetSecretValue on the own token secret)
- replace: `module.control_api[0]`, `module.control_portal[0]`, `module.docs_api[0]`
  `.aws_ecs_task_definition.this` and `aws_ecs_task_definition.docs_provision[0]`

The Stage E task manifest lists none of these families, so it is unchanged. Stack tests 132/132.
If the real plan differs, the intent check refuses it and nothing is applied.
