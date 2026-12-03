# Security review remediation

Review: `docs/aws-migration/agent-reports/2026-12-03-testing-cd-security-review/` (platform#339) of
platform#337 at `6fcbc88`: 0 Critical, 1 High, 2 Medium, 5 Low. All fixed in platform#337 before
anything was applied, except where marked.

| Finding | Fix |
| --- | --- |
| **H-1** session deployer (no approval) got RegisterTaskDefinition, RunTask and broad PassRole | Removed from the session deployer. New CI role and deployer `munaxa-shared-{ci,deployer}-nonprod-cd` in environment `aws-nonprod-cd`, trust pinned by `job_workflow_ref` to `testing-deploy.yml` and `aws-session.yml` on main; PassRole of 24 exact role ARNs to `ecs-tasks` only; the migration job of `aws-session.yml` uses this role. Session keeps only the edge A record. Test `testing_cd_has_its_own_narrow_role`, structure test `test_h1_...`. **Not done:** a file-path push ruleset or CODEOWNERS rule with the owner as bypass. The only identity that merges is the owner's own account (used by Claude), which a bypass would exempt, and a required owner review contradicts the owner's standing wish not to review PRs; recorded as a residual for the owner. |
| **M-1** migrate pins recorded before migrations succeeded | `plan-and-apply.sh` no longer records pins. Step 1 records them only after every migration exits 0; on failure it re-applies the recorded pins (old migrate task definitions) and fails, so services never roll past a failed migration. Structure test `test_m1_...`. |
| **M-2** zone deletion could leave a dangling delegation; no CAA | `prevent_destroy` on `aws_route53_zone.edge` (structure test `test_m2_...`), runbook in file 00 section 5 (Cloudflare NS records first), CAA added as a recommended owner step [O]. |
| L-1 guard accepted any image | The new image must be in the same ECR repository as before and one of the pins being deployed (`--pins`); tests added. |
| L-2 pins not bound to repositories | `pins.py` binds each key to its repository; test added. |
| L-3 Route 53 allow on `hostedzone/*`; session allowlist by type | Session allowlist now names `aws_route53_record.edge[0]` exactly (test `test_l3_...`). The policy stays on `hostedzone/*` with name and type conditions: the zone id exists only after the next apply. Residual, can be narrowed to the zone ARN afterwards. |
| L-4 `published()` checks | Requires event `workflow_run` or `workflow_dispatch`, head repository and repository equal to the product's, exact workflow path; test added. |
| L-5 deploy could cancel a pending `down` | Already mitigated: the deploy starts only when no `aws-session.yml` or `aws-terraform.yml` run is queued, waiting or running; the database stop is its own job outside the group; AWS backstop at 21:00 UTC. Residual race of seconds accepted. |

Also: the deployment no longer needs the session's `OPERATOR_CIDRS` secret; while Testing is up it
reuses the operator ranges of the live listener rules from the state (masked, never printed).

## Re-review (`d7fc90e`)

M-1, M-2, L-1, L-2, L-3 fixed; H-1 split accepted. New **N-1**: the L-4 check accepted only
`workflow_run` and `workflow_dispatch`, but munaxa-school's `publish-images-testing.yml` runs on
`push` to main, so School would never deploy. Fixed: each product's allowed start events
(`PUBLISH_EVENTS`: School `push` or `workflow_dispatch`, the others `workflow_run` or
`workflow_dispatch`), with a School test.

**Residual H-1 (owner risk):** the deployment role can run code with those 24 nonprod roles if
`testing-deploy.yml`, `aws-session.yml` or `scripts/aws/testing-cd/` change on main. Merges are made
under the owner's own account, so no ruleset can stop that; it follows from the owner's choice of
automatic Testing updates and is limited to Testing (nonprod), never production.

