# Two failed Testing runs on 14 Dec: why, and what happens next

Date: 14 Dec 2026, 16:30-16:45 UTC. Asked by Tamer: "Check aws testing session on platform, it has failed".
Read-only check. Nothing in AWS or GitHub was changed, re-run or started.

## Result in one line

Both failures are the safety guards doing their job, not a bug. Two infrastructure changes merged today
(not yet applied) change the Identity and Work API task definitions, and the automatic workflows are
built to refuse anything that is more than an image update until the owner Approves an apply.
Testing is down and nothing is running [V].

## The failed runs

| Run | Workflow | Started (UTC) | Failed step | Message |
| --- | --- | --- | --- | --- |
| [49309967622](https://github.com/munaxa/munaxa-platform/actions/runs/49309967622) | Testing deploy (CD, schedule) | 14:31 | Deploy to Testing | `REFUSED module.identity[0].aws_ecs_task_definition.this: container identity changes more than its image`; same for `module.work_api[0]`; "the plan changes more than images: this change needs the reviewed aws-terraform.yml apply (owner approval)" |
| [49334252531](https://github.com/munaxa/munaxa-platform/actions/runs/49334252531) | AWS Testing session (evening backstop "down", schedule) | 16:24 | Testing down | "the session plan changes more than the session: module.identity[0].aws_ecs_task_definition.this, module.work_api[0].aws_ecs_task_definition.this" |

[V] from the job logs. In the CD run the other 13 task definitions (new School/Work images) were
"allowed"; only the two above were refused, so the whole round stopped and the image pins in
`s3://munaxa-shared-tfstate-229251310592/nonprod/testing-images.json` did not move.
In the backstop run, "Is a session armed and live" said `live=false reason=NO_SESSION_ARMED`, the
"down" plan found the same 2 replacements and refused, and "Stop the database" still ran and succeeded.

## Cause

Two platform PRs merged on main today change the Terraform for those two containers (environment
settings, not images). Both PRs said so and said the next Testing start needs the owner Approve apply:

- [platform#448](https://github.com/munaxa/munaxa-platform/pull/448) (09:39 UTC, Work speed and security
  fixes): adds `TRUST_PROXY_HOPS` to work-api.
- [platform#457](https://github.com/munaxa/munaxa-platform/pull/457) (11:35 UTC, passkeys): sets
  `identity_passkeys = true` in `nonprod.tfvars`, which adds `IDENTITY_PASSKEYS`,
  `IDENTITY_PASSKEY_ANDROID_APPS` and `IDENTITY_PASSKEY_WEB_ORIGINS` to Identity.

The CD plan guard (`plan_guard.py`) only lets through task definitions whose image changes, and the
session workflow only lets "down"/"up" change session resources. Those are the intended limits from the
3 Dec CD design and security review.

## Live state checked [V] (AWS, 16:40 UTC)

- ECS cluster `munaxa-nonprod`: 0 services, 0 tasks.
- Load balancers: none.
- RDS `munaxa-nonprod-pg`: stopped.

So nothing is running and nothing is costing more than the normal idle baseline.

## What happens next

- Until the apply, every Testing deploy round and every evening backstop run will fail the same way.
  That is harmless while Testing is down (the backstop still stops the database).
- At the next Testing start (only when Tamer says start): run the reviewed `aws-terraform.yml` apply for
  nonprod (owner Approve [O]; expected change = the Identity and Work API task definitions), then
  dispatch Testing deploy so the newest images are pinned, then the usual session up and migrations.
  After that the scheduled runs go green again.
- No code fix is needed. Testing was not started.
