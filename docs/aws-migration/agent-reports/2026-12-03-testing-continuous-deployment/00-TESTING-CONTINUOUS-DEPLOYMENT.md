# Continuous deployment to Testing

Owner ask, 3 Dec 2026 18:13 UTC: "Start building CD for testing". Built only; Testing was not
started (owner: no test now, Testing stays off until he says start).

**Owner decision, 3 Dec 2026 18:36 UTC (decision card):** "Yes, automatic for app updates". New app
versions reach Testing without the Approve click; any infrastructure or permission change still waits
for the owner's Approve on the reviewed `aws-terraform.yml` path.

## 1. Result

- **[V] Built and tested offline** in munaxa-platform (this PR): a new workflow
  `.github/workflows/testing-deploy.yml` that brings Testing to the newest published build of every
  product by itself, a fixed DNS name for the Testing ALB so a session start needs no DNS change,
  and a narrow AWS permission for the pipeline.
- **[O] Two one-time owner steps** remain (section 5): one Approve click on the next reviewed apply
  (it creates the DNS zone and applies the update already on main), and one Cloudflare edit (four NS
  records, then point the six Testing hosts at `testing-edge.munaxa.com`). After that, no DNS change
  and no click per update.
- **[V] Running against AWS since 3 Dec 22:40 UTC.** The owner approved the reviewed apply (zone and
  14 task definitions), added the Cloudflare records, and run
  [47217631228](https://github.com/munaxa/munaxa-platform/actions/runs/47217631228) deployed Docs
  `cd02199` and Work `5776467` while Testing was down (section 7).

## 2. How Testing was updated until now

1. A PR merges in a product repo; its `publish-images-testing.yml` builds, scans and pushes images
   to ECR (automatic since 25 Nov).
2. A Claude thread opened a munaxa-platform PR that pinned the new digests in
   `envs/nonprod.tfvars` and declared the task definitions in `nonprod.expected-changes.json`.
3. After merge, a dispatched `aws-terraform.yml` apply waited for **the owner's Approve click**
   (aws-nonprod environment), and had to run while Testing was down.
4. To test, a thread armed H-20, ran `aws-session.yml up`, ran each migration through the AWS
   connector, and **the owner changed six Cloudflare CNAMEs** to the new ALB name.

## 3. How it works now

```
merge in a product repo
  -> publish-images-testing.yml (unchanged: CI green, verified, HIGH/CRITICAL scan clean, ECR testing-sha-<commit>)
  -> testing-deploy.yml, every 15 minutes or by hand:
       resolve: newer published build on main for each product?  (reads only)
       deploy:  Testing down -> task definitions move to the new images (nothing starts)
                Testing up   -> new migrate images, migrations, then services roll; wait until stable
       records the running pins in the state bucket (nonprod/testing-images.json)
aws-session.yml up -> same pins; afterwards job "Database migrations" runs every product's migrations
DNS: id/docs/work/school/control-api.test and operator-test -> CNAME testing-edge.munaxa.com (once)
     testing-edge.munaxa.com -> Route 53 alias of the current ALB (created at up, removed at down)
```

### 3.1 Which build is deployed (`scripts/aws/testing-cd/resolve_images.py`)

A product moves to a commit only when all of these hold; otherwise it keeps its images:

1. ECR holds every image of the product tagged `testing-sha-<commit>` (School admin:
   `-nonprod`). Only that product's `publish-images-testing.yml` on main can push those tags
   (publisher role trust), after green CI, verification and a clean scan. Tags are immutable.
2. That workflow has a **successful** run for the commit (an image left by a failed verification is
   never deployed).
3. The commit is on the product's main (GitHub compare API).
4. The commit is newer than what Testing runs (never back to an older build, even if an older publish
   finishes last).

**Docs digests (fix after the first real run, 3 Dec 20:34 UTC).** The first dispatched run assumed
the new CD role and read Identity and Control, then stopped on `ecr:DescribeImages` for
`munaxa-docs/api`: the Docs ECR repositories were created by the Docs Terraform and carry
`Project = MunaxaDocs, Environment = Production`, and every deployer's guardrails
(`NeverMunaxaDocsProductionByTag`, `NeverAnotherProjectByTag`) refuse any action on such a resource,
reads included (confirmed with the IAM policy simulator: explicit deny). That control is kept. For
Docs, the resolver instead reads each image's digest from the `digest-<target>` artifact that the
same successful `publish-images-testing.yml` run on main writes after pushing and verifying the
image; the line must be `<registry>/munaxa-docs/<image>@sha256:..` of that exact repository or the
run is refused. The commit comes from the artifact's `<target>.sha` file (munaxa-docs records it),
never from the run's head_sha, which for a dispatched run is main's head rather than the built commit
(review 02 M-1); artifacts without it are skipped. The GitHub token is sent to api.github.com only,
never to the storage URL the artifact download redirects to, and only GitHub's artifact storage
hosts are accepted, with each file capped at 4 KiB (review 02 L-2). The plan guard and the four rules above are unchanged.

### 3.2 What the pipeline may change (`scripts/aws/testing-cd/plan_guard.py`)

Every plan is checked before apply. Allowed: task definitions replaced where nothing but container
`image` changes, and each changed image is an ECR digest of this account's `munaxa-*` repositories;
while Testing is up, services updated in place on `task_definition` only. **Anything else is
refused** (an environment variable, a role, a secret, a rule, a new or deleted resource) and must go
through the reviewed `aws-terraform.yml` apply with the owner's approval, as before.

### 3.3 Pins file

The running pins are recorded in `s3://munaxa-shared-tfstate-229251310592/nonprod/testing-images.json`
(state bucket, state key encryption) after each successful apply. `aws-session.yml`,
`aws-terraform.yml` (nonprod) and `testing-deploy.yml` pass it as the last `-var-file`, so no plan
reverts a deployment and the reviewed path's declared intent no longer lists image changes. Before
the first deployment the file does not exist and the `images` map of `envs/nonprod.tfvars` is used.
Production is unchanged: its pins stay in reviewed PRs.

### 3.4 Safety around the shared Terraform lock

- The deploy job shares the concurrency group `aws-terraform-nonprod` with sessions and reviewed
  applies, and Terraform's state lock. GitHub cancels an older pending run in a group, so the deploy
  only starts when no `aws-session.yml` or `aws-terraform.yml` run is queued, waiting or running.
- It re-reads the pins before applying and stops if another deployment happened in between.
- A half-up Testing (ALB without services or the reverse) is refused.
- A `down` that cannot read the pins still plans with the tfvars map (a shutdown is never blocked).

### 3.5 Stable DNS name (`infra/aws/stack/edge.tf`)

A persistent public Route 53 zone `testing-edge.munaxa.com` (US$0.50 a month [E]); while
`edge_enabled`, its apex is an A alias of the ALB. The session may now create or delete that record
(added to its allowed types). The certificate and the six host names are unchanged.

### 3.6 Permissions (`infra/aws/bootstrap/iam_testing_cd.tf`, after review H-1)

The pipeline has **its own** GitHub environment `aws-nonprod-cd` (no required reviewer, owner
decision) and **its own** CI role and deployer, separate from the Testing session's:

| Role | Trust or permission |
| --- | --- |
| `munaxa-shared-ci-nonprod-cd` | GitHub OIDC: munaxa-platform (immutable ids), environment `aws-nonprod-cd`, `refs/heads/main`, and `job_workflow_ref` only `testing-deploy.yml` or `aws-session.yml` on main. May only assume the deployer below. |
| `munaxa-shared-deployer-nonprod-cd` | Inline: the nonprod deployer's whole document (state, every guardrail) plus denies on security-group rules, network placement, ELB writes and service create/delete. Managed: plan reads (`deployer-read`, `deployer-nonprod-session-read`); `ecs:RegisterTaskDefinition`/`DeregisterTaskDefinition` on `task-definition/munaxa-nonprod-*` (and on `*` only with request tags Project = munaxa, Environment = nonprod); `ecs:UpdateService` on `service/munaxa-nonprod/*`; `ecs:RunTask` on the five migrate families in the nonprod cluster; `iam:PassRole` of the **24 exact** execution and task roles the nonprod task definitions name, to ECS tasks only. |
| `munaxa-shared-deployer-nonprod-session` (unchanged otherwise) | One new managed policy `...-session-edge`: `route53:ChangeResourceRecordSets` for the name `testing-edge.munaxa.com`, type A only. No task-definition, RunTask or PassRole change. |

The role ARNs are written in the workflows (not repository variables, which settings could change).
Applied through the AWS connector after the re-review, with `import` blocks so the next CloudShell
bootstrap apply adopts the roles, managed policies and attachments (inline policies are rewritten by
PutRolePolicy). Terraform test `testing_cd_has_its_own_narrow_role` pins these limits.

## 4. Tests

| Check | Result |
| --- | --- |
| `terraform test` bootstrap (mock provider) | 34/34 pass (new: `testing_cd_has_its_own_narrow_role`) |
| `terraform test` stack | 254/254 pass before; new `tests/edge-dns.tftest.hcl` 5/5 |
| `scripts/aws/testing-cd` unit and structure tests (fake ECR, GitHub, ECS) | 31/31 pass: newest build chosen; no run, not on main, older or incomplete builds skipped; foreign images and any non-image change refused; services only when up; migrations in order, pinned image only, stop on failure |
| `scripts/aws/connector` tests (workflow structure, H-20) | 164/164 pass |
| `actionlint`, `shellcheck` | clean |
| Declared intent `nonprod.expected-changes.json` | valid, 15 changes |

## 5. Owner steps (one time) [O]

1. **Approve** the next `aws-terraform.yml` apply of nonprod (a Claude thread dispatches it). It
   creates the zone and applies the 14 task definitions already on main. No start, no cost beyond the zone.
2. **Cloudflare, once** (Claude sends the exact values after step 1): add four `NS` records named
   `testing-edge` with the four Route 53 name servers, then change the six Testing CNAMEs (`id.test`,
   `docs.test`, `work.test`, `school.test`, `control-api.test`, `operator-test`) to
   `testing-edge.munaxa.com`. DNS only (grey cloud), as today.
3. **Recommended (review M-2):** a CAA record on `munaxa.com` naming the certificate authorities in
   use (`amazon.com` for AWS certificates, plus the ones Cloudflare lists for its own certificates),
   so no other authority can issue a certificate for a Munaxa name. Claude prepares the exact values.

**Runbook, removing the stable name (review M-2):** delete the four `testing-edge` NS records in
Cloudflare FIRST, then remove `lifecycle { prevent_destroy = true }` from `aws_route53_zone.edge` and
apply. In the other order the name stays delegated to name servers nobody controls.

## 6. Known limits and follow-ups

- Starting Testing still needs a thread (H-20 arming as root through the connector, then `up`). The
  migrations after `up` are now automatic; seeds and one-off data steps are not.
- The connector guard `e1-task-guard.py` compares task definitions with
  `envs/nonprod.stage-e-tasks.json`, whose image digests are not updated by the pipeline. Manual Stage
  E tasks (bootstrap, probe, School provision, Work demo) need that manifest refreshed first.
- **[O] The 15-minute schedule has not fired yet.** From the merge (3 Dec 19:55 UTC) to 4 Dec 00:45 UTC
  GitHub started no scheduled run of `testing-deploy.yml`, also after #349 re-registered it; the
  workflow is active and every manual run works, and githubstatus.com showed no Actions incident.
  Until it fires, the thread that starts Testing first runs Testing deploy by hand (about 3 minutes),
  so a start always gets the newest builds. If it stays silent, the reliable alternative is for
  each product's publish workflow to dispatch it, which needs a narrow cross-repository token: a new
  secret, so an owner decision and a security review first.

## 7. First real runs (3 Dec 2026, 20:30 to 22:40 UTC)

Each failed run stopped before any apply; no AWS resource changed until the green run.

| Run | Stopped at | Fix (each re-reviewed, review folder files 02 and 03) |
| --- | --- | --- |
| 47197332440 | `ecr:DescribeImages` on `munaxa-docs/*` denied: those repositories carry Docs Production tags and every deployer guardrail refuses them | Kept the deny. Docs digests and source commits come from its publish runs' `digest-<target>` artifacts (#341, munaxa-docs#201) |
| 47200818115 | `terraform init`: the step held the deployer's keys, and the backend tried to assume the deployer from itself | Terraform runs as the CI role; the deployer's keys reach only AWS CLI steps (#343) |
| 47203731428 | Guard: `enable_fault_injection` unknown on replacement (provider optional and computed) | Unknown allowed only while at the AWS default (#344) |
| 47211373659 | Guard: `ipc_mode`, `pid_mode`, `tags`, `task_role_arn` empty in state, null in plan | Empty equals unset, as for container definitions (#346) |
| 47217631228 | Green: 9 task definitions replaced (Docs `cd02199`, Work `5776467`), pins recorded | |

The IAM roles were created through the AWS connector at 20:00 UTC exactly as `iam_testing_cd.tf`
(both roles, two inline and two managed policies, four attachments; read back). The stable name's
delegation could not be checked from the agent environment (public DNS lookups are blocked there);
it is exercised at the next `aws-session.yml up`.
