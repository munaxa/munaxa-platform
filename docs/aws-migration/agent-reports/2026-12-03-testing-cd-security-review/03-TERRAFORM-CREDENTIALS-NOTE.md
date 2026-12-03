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
