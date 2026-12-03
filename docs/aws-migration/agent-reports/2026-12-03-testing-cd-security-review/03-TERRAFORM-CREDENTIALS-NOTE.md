# Note: Terraform credentials in the CD jobs (munaxa-platform#343)

- Date: 3 Dec 2026, about 21:00 UTC. Read-only review of #343 head `89fa40d`. No IAM change in the PR.
- Context: the first real deploy failed at `terraform init`. The step had exported the CD deployer's keys, and the
  stack's backend and provider `assume_role` then tried to assume the deployer from itself (AccessDenied,
  `sts:SetSourceIdentity`).

## Result: no findings

- Terraform now runs with the CD **CI role's** credentials. That role may only `sts:AssumeRole` and
  `sts:SetSourceIdentity` on the CD deployer (`iam_testing_cd.tf`), so every Terraform call still acts as the
  deployer, through the backend and provider `assume_role`, exactly as aws-session.yml does.
- The deployer's keys reach only the AWS CLI calls (`fetch-pins.sh`, `put-pins.sh`, `run_migrations.py`) through a
  `deployer()` wrapper. Nothing is exported before Terraform runs, and a structure test enforces that. The rollback
  branch's `plan-and-apply.sh cd/current.json up` also runs as the CI role.
- aws-session.yml's migration job runs `terraform output` before it takes the deployer's keys.
- The IAM boundary is unchanged: the CI role can do nothing itself, and the deployer is the one reviewed in files 00
  to 02.

## Plan guard: `enable_fault_injection` (munaxa-platform#344, `7d03aef`), about 21:15 UTC: no findings

On the first real plan the guard refused 4 Work task definition replacements. AWS provider 6.67 plans the optional,
computed `enable_fault_injection` as unknown, and the stack never sets it. #344 lets **only that attribute** be unknown,
and only when the plan holds no known value for it and the old revision has the AWS default (`false` or null).
Setting it in configuration produces a known change, which is still refused, and the attribute only turns on the ECS
fault-injection endpoints anyway. The attribute loop now also visits keys that exist only in `after_unknown`. Before,
an attribute that appeared only there was skipped, so this closes a small gap in the guard. Listing every refused
attribute at once changes no decision.

## Plan guard: empty equals unset (munaxa-platform#346, `4299f3a`), about 22:00 UTC: no findings

`ipc_mode`, `pid_mode`, `tags` and (with no task role) `task_role_arn` are `""` or `{}` in state and null in the plan,
so every image-only replacement was refused. #346 compares task definition attributes through `_norm`, which drops
only `None`, `""`, `[]` and `{}`. `false` and `0` stay real values. A real value that becomes empty, or the reverse,
is still a change, at the top level and inside nested blocks. The name-keyed sort only makes order-free lists such as
volumes order-insensitive. A real task role, network, IPC or PID mode, or tag still cannot change through CD.
