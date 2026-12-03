# Testing continuous deployment: independent security review

- Date: 3 Dec 2026, 18:40 to 19:30 UTC
- Reviewed: munaxa-platform#337, branch `claude/project-thread-7lncf4`, head `6fcbc88` (21 files)
- Asked by: the project coordinator, after the owner's "Start building CD for testing" (18:13 UTC) and the owner's
  decision card (18:36 UTC): image-only updates reach Testing without the owner's Approve click; infrastructure
  and permission changes must still need it.
- Scope: read-only. No code changed in #337, nothing applied to AWS, Testing stays off. AWS was only read
  (IAM, ECR, Route 53 list and describe calls through the root connector).
- Builder report: `2026-12-03-testing-continuous-deployment/`

## Result

**0 Critical, 1 High, 2 Medium, 5 Low.**

The workflow trigger surface, the OIDC trust and the plan guard's handling of Terraform plans are sound. The main
problem is in IAM: to let the workflow deploy without an approval, #337 gives the **no-approval session deployer**
the power to register any task definition and run tasks, with `iam:PassRole` to every `munaxa-nonprod-*` role.
From then on the "infra and permission changes need the owner's Approve" rule is enforced only by a Python script
on munaxa-platform `main`, which needs 0 human approvals to change. IAM no longer enforces it.

| ID  | Rating | Finding                                                                                                              |
| --- | ------ | -------------------------------------------------------------------------------------------------------------------- |
| H-1 | High   | The session deployer (no approval) can run any code with any nonprod task or execution role; the plan guard is the only barrier |
| M-1 | Medium | A failed migration is skipped on the next round, so services move to new code on the old schema                  |
| M-2 | Medium | The Cloudflare NS delegation can be left dangling (subdomain takeover of all six Testing hosts)                    |
| L-1 | Low    | The plan guard does not tie a container's new image to its own repository or to the resolved pins                 |
| L-2 | Low    | The pins file is written by the no-approval role and its check does not tie keys to repositories                  |
| L-3 | Low    | The Route 53 allow covers every hosted zone, and aws-session.yml accepts any `aws_route53_record` address         |
| L-4 | Low    | `published()` does not check the run's event or head repository                                                   |
| L-5 | Low    | A queued deploy can still cancel a pending session `down` (concurrency race)                                       |

## What was verified and holds

- **Who can start it.** Triggers are `schedule` and `workflow_dispatch` only, with no inputs. There is no
  `pull_request` or `pull_request_target`, so forks of this public repository cannot start it or get its tokens.
  Scheduled runs use the default branch only, and both jobs check `github.ref == refs/heads/main`.
- **OIDC trust.** `ci-nonprod-session` trusts only `sub = repo:munaxa/munaxa-platform:environment:aws-nonprod-session`,
  `aud = sts.amazonaws.com` and `ref = refs/heads/main`. The session deployer trusts only that CI role with source
  identity `github-actions`. A branch run, even with an edited workflow, gets no credentials.
- **Third-party actions** are pinned by commit SHA. `checkout` does not keep credentials. Scripts run with `python3 -I`.
- **Plan guard (`plan_guard.py`).** It works on `terraform show -json` of the saved `tfplan`, and that same `tfplan` is
  applied, so nothing changes between the check and the apply. Every resource change other than `no-op` and `read` is
  refused unless it is a task definition replacement or (when up) a service update. `forget`, `create`, `delete`, any
  data source, and every other type are refused. In task definitions every attribute except the 4 computed ones must stay
  equal (task and execution role, network mode, CPU, memory, volumes, tags). Container definitions are compared field by
  field with only `image` excluded, and the new image must be an ECR digest. Services may change only `task_definition`,
  and unknown values count as changes. I found no way to get a non-image change through the guard (but see L-1).
- **Image provenance.** All 15 ECR repositories are `IMMUTABLE` (checked in AWS). Only each product's
  `publish-images-testing.yml` on main can push `testing-sha-*` tags (publisher role trust). The resolver also needs
  a successful publish run, the commit on main, and the commit after the running one. Withdrawn digests are still refused
  by the `var.images` validation (`withdrawn-images.tf`), because the pins go in through that variable.
- **Reviewed applies stay honest.** aws-terraform.yml (nonprod) now reads the pins. A plan that differs from them shows
  task definition replacements, and `check-plan-intent.sh` refuses those unless they are in `nonprod.expected-changes.json`.
  aws-session.yml still refuses task definition changes through its type allow-list.
- **Production is not reachable.** PassRole is limited by name to `munaxa-nonprod-*`, and the inherited denies
  `NeverTheOtherEnvironmentByTag`/`ByName` and `NeverMunaxaDocsProduction` cover the new ECS tagging allow.
- **Not applied yet.** `munaxa-shared-deployer-nonprod-session-cd` does not exist in AWS (GetPolicy NoSuchEntity). The
  session deployer still has only `deployer-read` and `nonprod-session-read` attached. The only hosted zone today is the
  private `nonprod.munaxa.internal`. Fixing H-1 before the bootstrap apply costs nothing.

## H-1 (High): the no-approval session deployer can run any code with any nonprod role

**Where:** `infra/aws/bootstrap/iam_session_cd.tf` (`CdOwnTaskDefinitions`, `CdTaskDefinitionsWithOwnTags`,
`CdMigrations`) together with the existing `SessionPassOwnRoles` in `iam_session.tf`.

Before #337, the session deployer could only create and delete the ALB and services, and point services at task
definitions that a reviewed, owner-approved apply had registered. After #337 the same role, used by aws-session.yml
and testing-deploy.yml in `aws-nonprod-session` (no reviewer), can also:

1. `ecs:RegisterTaskDefinition` for any `munaxa-nonprod-*` family, with **any content**: any image from any registry,
   any command, any environment, any `secrets` reference, any task role and execution role. IAM cannot see a task
   definition's content.
2. `iam:PassRole` for every `arn:aws:iam::…:role/munaxa-shared/munaxa-nonprod-*` to `ecs-tasks` (existing statement,
   which had no effect before because the role could register nothing).
3. `ecs:UpdateService` (existing) to point a running service at that revision, or `ecs:RunTask` on the 5 migrate
   families. `RunTask` also accepts `overrides` (command, task role, execution role), so even an unchanged migrate image
   can run any command with any passable role. I know of no IAM condition key that limits RunTask overrides. The AWS
   documentation lists only `ecs:cluster` and the task definition resource for this case.

The roles that can be passed today (checked in IAM) include execution roles with `secretsmanager:GetSecretValue`
(every product's database and application secrets, the db-admin role, and the RDS master secret through the
workload boundary's `OwnRdsMasterSecret`) and `munaxa-nonprod-control-api-task` (`kms:Sign` with Control's nonprod
licence key and `secretsmanager:PutSecretValue`).

So anyone who can get code onto munaxa-platform `main` can make the next scheduled run (or a dispatch) read every
nonprod secret and sign Control licences, **without the owner's Approve**. That code can be a change to
`plan_guard.py`, `testing-deploy.yml`, `aws-session.yml` or any script they call. The "Protect main" ruleset
requires a pull request with **0 approvals** and 3 status checks, and Claude threads merge under the standing
merge rule. The workload boundary still keeps this inside nonprod. That is why this is High and not Critical.

This is separate from the risk the owner accepted. A product repository's `main` reaching Testing as an image runs
that product's code with that product's roles only. H-1 is wider: one change on the platform repository can run
code with every product's roles and secrets.

**Fix (before the bootstrap apply):**

1. Take `RegisterTaskDefinition`, `DeregisterTaskDefinition` and `RunTask` **off the session deployer**. Put them on a
   separate CD deployer and CD CI role whose OIDC trust needs a new GitHub environment (e.g. `aws-nonprod-cd`, main only).
   Also pin the workflow file through `job_workflow_ref` = `munaxa/munaxa-platform/.github/workflows/testing-deploy.yml@refs/heads/main`,
   the same pattern the image publisher roles already use. aws-session.yml then keeps its old, narrower power. Its new
   "Database migrations" job either moves to testing-deploy.yml (dispatch after `up`) or uses the CD role through the
   same file pin.
2. On the CD deployer, grant `iam:PassRole` only for the exact role ARNs that the stack's CD-managed task definitions
   use today, listed one by one, not `munaxa-nonprod-*`. Leave out the session cleanup, backstop and any role no
   CD-managed task definition names.
3. Add a push ruleset on munaxa-platform `main` ("Restrict file paths", owner as the only bypass actor) for
   `.github/workflows/testing-deploy.yml`, `.github/workflows/aws-session.yml`, `scripts/aws/testing-cd/**` and
   `infra/aws/bootstrap/**`. Then a change to the no-approval path itself needs the owner, which is what his decision asked
   for. Please check that the organisation's plan offers push rulesets for this repository. If it does not, use a
   `CODEOWNERS` entry for these paths with "Require review from Code Owners" turned on in the ruleset.
4. Optional: stop `RunTask` overrides from being useful by having `run_migrations.py` and the guard check after the
   fact (CloudTrail RunTask with `overrides` alerts to the ops topic). This only detects, it does not prevent.

If 1 to 3 are not done, the owner should know that "infra and permission changes still need my Approve" holds only
for changes made through Terraform by honest code, not against a change to the platform repository's main.

## M-1 (Medium): a failed migration is skipped on the next round

**Where:** testing-deploy.yml "New migrate images and their migrations", and `plan-and-apply.sh`, which runs
`put-pins.sh` right after each apply.

With Testing up, step 1 applies the new migrate task definitions and **records the pins** (`step1.json`, with the new
`*_migrate` digests) **before** `run_migrations.py` runs. If a migration then fails, the job stops and the services
stay on the old images. That part is correct. But the next round (15 minutes later) resolves from the recorded pins.
The migrate pins already equal the new build, so `migrate_changed` is empty and the step prints "No new migrate image".
The services then roll to the new code **without the migration ever having succeeded**. The same happens to every
product after the failed one, because `run_migrations.py` stops at the first failure. The next session `up` runs all
migrations again and repairs this, but until then new code runs on the old schema. Migrations also carry security
changes: the 3 Dec `salary_viewer_role` and row-level security policies arrive as migrations.

**Fix:** record the pins of step 1 only after `run_migrations.py` exits 0. One way is to give `plan-and-apply.sh` a
`--no-record` flag for step 1 and call `put-pins.sh` after the migrations. Another is to keep a separate
`migrated` map in the pins file and compute `migrate_changed` against it. Add a test: migration fails, next round
must run it again before the services move.

## M-2 (Medium): dangling NS delegation, a subdomain takeover of all six Testing hosts

**Where:** `infra/aws/stack/edge.tf` `aws_route53_zone.edge` and the owner's one-time Cloudflare step (4 NS records
`testing-edge`, 6 CNAMEs to `testing-edge.munaxa.com`).

The zone is persistent, which is right. But it is destroyed by `terraform destroy`, by a Testing teardown, or by setting
`edge_dns_name = ""`, and nothing reminds anyone to remove the Cloudflare NS records first. A delegation to Route 53 name
servers that no longer host the zone is a known takeover pattern. An attacker creates `testing-edge.munaxa.com` zones in
their own account until one lands on the same name servers. Because the six Testing hosts are CNAMEs to that name, the
attacker then answers for `*.test.munaxa.com` and `operator-test.munaxa.com`. They can also get publicly trusted
certificates for those hosts by HTTP or DNS validation, and so phish the Testing sign-in. I could not confirm in AWS
documentation how hard Route 53 makes it to get the same name servers again. Treat it as feasible.

**Fix:** `lifecycle { prevent_destroy = true }` on `aws_route53_zone.edge`, with a stack test. Write a runbook line in the
builder report and `infra/aws/README.md`: remove the 4 Cloudflare NS records before the zone is ever removed. Add CAA
records on `munaxa.com` naming only the certificate authorities actually used (Amazon for ACM, plus Cloudflare's if its
proxy is on), so a hijacked name cannot easily get a certificate. Optional: DNSSEC on the zone.

Between sessions the zone exists but has no apex record, so the six hosts return no answer. That is not a takeover risk.

## L-1 (Low): the plan guard does not tie a new image to its repository or to the resolved pins

`PIN_RE` accepts any `munaxa-*/…` repository in the account, so the guard would allow `work_api`'s container to
change to the `munaxa-control/api` or `munaxa-docs/antivirus` image. Role and secrets stay the same, but different code
runs with them. Today `resolve_images.py` never produces this. It needs a tampered pins file (L-2) or a resolver bug.

**Fix:** in `check_task_definition`, require `repo(new image) == repo(old image)` (the part before `@`). Also pass
`cd/next.json` to the guard and require every new image to be one of its pins.

## L-2 (Low): pins file integrity

`s3://munaxa-shared-tfstate-229251310592/nonprod/testing-images.json` can be written by both nonprod deployers,
including the no-approval session deployer (`State` statement on `nonprod/*`). It feeds every nonprod plan.
`pins.py check` accepts any key to any `munaxa-*` repository mapping, and any older digest that is not withdrawn.
A forward-resolving CD run corrects a rollback within 15 minutes, and aws-terraform.yml's intent check refuses the
resulting replacements. The person who can write it can also write the Terraform state, so this adds little attack
surface. **Fix:** bind each key to its repository in `pins.py` (the resolver's `PRODUCTS` table), and confirm that
versioning is on for the state bucket so a bad write can be rolled back.

## L-3 (Low): Route 53 scope

`CdEdgeRecordOnly` allows `route53:ChangeResourceRecordSets` on `hostedzone/*`. The name and type conditions are correct,
including the `Null` checks. Scope the resource to the zone's ARN once the zone exists (a bootstrap variable, as is
done for other stack ARNs). The record's value is not limited: the role can point the name at any IPv4 address, and
that redirects all six Testing hosts. Only the session and CD roles can do this, so it falls under H-1's precondition.
Separately, aws-session.yml's type allow-list now accepts any `aws_route53_record` address. Narrow it to
`aws_route53_record.edge[0]`.

## L-4 (Low): `published()` checks too little of the run

`resolve_images.py published()` accepts any successful run whose `head_branch` is `main` and whose path ends with the
workflow name. A fork's `main` also reports `head_branch = main`. Today the publish workflow has no pull request
trigger, and only the publisher role (main, `image-testing` environment, that workflow file) can push the tag, so this
is defence in depth. **Fix:** also require `event` in (`push`, `workflow_dispatch`),
`head_repository.full_name == munaxa/<repo>`, and `path == .github/workflows/publish-images-testing.yml` exactly.

## L-5 (Low): concurrency race with `down`

The deploy job shares `aws-terraform-nonprod` with aws-session.yml, and GitHub keeps only one pending run per group.
The "Decide" busy check narrows the window but does not close it. A `down` queued after "Decide" and before the deploy
job enters the group can be the older pending run and get cancelled. Testing would then stay up until the EventBridge
backstop (cost and exposure, not data). **Fix:** have aws-session.yml `down` use its own group and rely on the
Terraform state lock (`-lock-timeout`), or re-run the busy check as the first step of the deploy job and exit if busy.

## Not findings

- Image updates from product `main` without the owner: accepted by the owner at 18:36 UTC.
- The `e1-task-guard` manifest goes stale after CD: a known gap listed by the builder. It only matters for operations.
- New code briefly runs before migrations at session `up` (services start, then the "Database migrations" job). This is
  the same as before #337.

## Hand-off

Findings were sent to the builder thread "Build continuous deployment to Testing", which fixes them. H-1 and M-2 should
be fixed before the bootstrap policy and the zone are applied. Nothing in this review changed AWS or #337.
