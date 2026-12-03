# Re-review of the fixes (munaxa-platform#337 at `d7fc90e`)

- Date: 3 Dec 2026, about 19:05 UTC. Read-only; nothing applied to AWS; Testing stays off.
- Builder's remediation note: `2026-12-03-testing-continuous-deployment/01-REVIEW-REMEDIATION.md`

## Status of the findings

| ID  | Status | What changed and what I checked |
| --- | ------ | ------------------------------- |
| H-1 | **Reduced, residual is an owner-accepted risk** | `iam_testing_cd.tf`: its own CI role `munaxa-shared-ci-nonprod-cd` and deployer `munaxa-shared-deployer-nonprod-cd`. The trust needs aud, `sub = …:environment:aws-nonprod-cd`, `ref = refs/heads/main` and `job_workflow_ref` set to `testing-deploy.yml` or `aws-session.yml` on main (AWS STS supports GitHub's `job_workflow_ref` claim as a condition key). PassRole is limited to 24 exact role ARNs, to `ecs-tasks` only. The deployer has no ALB or service create or delete, no security group or placement change, and carries every nonprod deployer deny. The session deployer is back to what it had before, plus the one A record (`…-session-edge`). Role ARNs are written into the workflows, not taken from changeable variables. **Residual:** the CD role can still register any task content and run the migrate tasks (overrides included) with those 24 roles, including the execution roles that read secrets and `control-api-task`. Anyone who changes `testing-deploy.yml`, `aws-session.yml` or `scripts/aws/testing-cd/**` on `main` can therefore run any code in Testing with nonprod secrets. Main needs 0 approvals, and merges are made under the owner's own GitHub account, so a ruleset with the owner as bypass cannot separate them. This is the price of the owner's 18:36 UTC decision (no Approve click). It stays inside nonprod. |
| M-1 | Fixed | `plan-and-apply.sh` no longer records pins. Step 1 records them only after `run_migrations.py` exits 0. On failure it re-applies the recorded pins (the migrate task definitions go back) and fails the job, so the next round tries the migration again before the services move. |
| M-2 | Fixed (CAA is an owner step) | `prevent_destroy` on `aws_route53_zone.edge`, with a test and the runbook line "remove the Cloudflare NS records first". CAA on munaxa.com is left to the owner in Cloudflare. |
| L-1 | Fixed | The guard needs the same repository as before and one of the pins being deployed (`--pins`). |
| L-2 | Fixed | `pins.py check` ties each key to its own repository. |
| L-3 | Partly fixed | The aws-session allow-list names only `aws_route53_record.edge[0]`. The IAM resource stays `hostedzone/*` until the zone id exists. The only zone in the account today is private (`nonprod.munaxa.internal`). |
| L-4 | Fixed, but see N-1 | Exact path, head repository and repository are checked, and the event must be `workflow_run` or `workflow_dispatch`. |
| L-5 | Documented, not changed | Low. The EventBridge backstop still stops a session that a cancelled `down` left running. |

## New finding

**N-1 (Low, it breaks a feature; not a security hole): School would never deploy automatically.** munaxa-school's
`publish-images-testing.yml` runs on `push` to main, while Identity, Control, Docs and Work run on `workflow_run`.
The new event check in `published()` refuses `push`, so every School build is skipped with "has no successful run".
It fails safe. **Fixed at `f2a49bc`** (verified): each product has its own allowed start events (School `push` or `workflow_dispatch`, the others `workflow_run` or `workflow_dispatch`), and there is a School test (builder: 32/32 pass).

## Also noted

- `plan-and-apply.sh` now reads the operator ranges from the `source_ip` conditions of the listener rules in state.
  If any other rule ever carried a `source_ip`, the plan would change a listener rule and the guard would refuse it.
  That fails closed.
- A side note, not in scope: the Testing image publisher roles' trust (`iam.tf` publisher_trust) checks aud, sub
  and ref only, not the workflow file. An earlier project note said it was pinned to the file.

## Result

0 Critical. 0 High open in code. **H-1's residual is an owner-accepted risk** of the no-approval design. 0 Medium open.
N-1 fixed at `f2a49bc`. Open Lows: L-3 IAM scope until the zone exists, and L-5.
