# GitHub Actions cost if the Munaxa repositories go private (GitHub minutes vs AWS CodeBuild runners)

Date: 4 Dec 2026. Owner question (19:34 UTC): "Based on past runners on GitHub, how much will it cost me on AWS?"
Scope: read-only analysis. Nothing was changed in GitHub or AWS.
Labels: **[V]** verified, **[E]** estimated, **[R]** recommended, **[O]** owner action.

## Answer in short

- At today's pace the 7 repositories use about **45,000 Actions minutes a month** (last 30 days), and the last two weeks ran at about **80,000 a month** [V].
- On AWS CodeBuild runners in eu-central-1 that is about **US$500 a month** (x86 medium, the size closest to today's runners), **US$400** on ARM medium, or **US$250 to 325** on the small 2 vCPU sizes; at the two-week pace about **US$890** on x86 medium [E].
- The same minutes billed by GitHub on private repositories cost about **US$255 a month** (US$0.006 a minute after 2,000 free), about **US$340** if jobs run 30% slower on the smaller private runners, and about **US$470 to 610** at the two-week pace [E].
- **CodeBuild is not cheaper than GitHub's own paid minutes for this workload.** GitHub's private 2-core runner (US$0.006) costs about the same as CodeBuild small (US$0.005, only 3 GB memory) and less than CodeBuild medium (US$0.010).
- **Going private also removes the owner "Approve" gates** on GitHub Free and Team: required reviewers on environments work in private repositories only on GitHub Enterprise [V, GitHub docs]. The AWS Terraform apply and session workflows rely on them.
- **[R] Stay public while building** (US$0). If the code must be private, use GitHub's own minutes, not CodeBuild, and plan for GitHub Enterprise (or another approval method) to keep the Approve gates.

## 1. Measured usage [V]

Source: GitHub REST API, every workflow run created 5 Sep to 4 Dec 2026 in munaxa-school, munaxa-control, munaxa-docs, munaxa-platform, munaxa-work, munaxa, munaxa-identity, and every job of those runs (`filter=all`). Job minutes are `completed_at - started_at`, rounded up per job the way GitHub bills. Two of about 3,700 job lists returned HTTP 502 and are missing (negligible).

- 3,673 runs, 16,714 jobs, **70,807 billed minutes in 90 days** (62,534 unrounded).
- **Every job runs on `ubuntu-latest`** (no Windows, macOS, ARM or larger runners). On public repositories `ubuntu-latest` is a 4 vCPU, 16 GB machine; on private ones it is 2 vCPU, 7 GB.
- Median job 3.3 minutes, mean 3.7.

| Period | Billed minutes |
| --- | --- |
| Sep (from 5 Sep) | 5,909 |
| Oct | 19,157 |
| Nov | 30,965 |
| 1 to 4 Dec | 14,776 |
| **Last 30 days (4 Nov to 4 Dec)** | **44,879** (10,848 jobs) |
| Last 2 weeks (W48 + W49) | 31,911, about 80,000 a month pace |

By trigger (90 days): pull_request 37,636, push 28,485, workflow_run 1,928, schedule 1,531, workflow_dispatch 1,227.

Top workflows, last 30 days:

| Repository | Workflow | Minutes |
| --- | --- | --- |
| munaxa-platform | CI | 14,815 |
| munaxa-docs | CI | 10,519 |
| munaxa-work | CI | 8,400 |
| munaxa-platform | AWS Terraform | 3,185 |
| munaxa-platform | AWS Testing session | 1,779 |
| munaxa-school | CI | 1,600 |
| munaxa-identity | CI | 1,202 |
| munaxa-work | Publish images to ECR for Testing | 958 |
| munaxa-school | Publish images to ECR for Testing | 561 |
| munaxa-control | CI | 479 |

Docs CI runs about 11 parallel jobs a run (integration with real PostgreSQL, container images, release smoke, 5 end-to-end jobs), about 4 to 8 minutes each.

**Testing deploy (15-minute schedule, `testing-deploy.yml`):** 8 runs since 3 Dec (6 dispatched, 2 scheduled), 2.25 billed minutes a run on average. GitHub has fired the schedule only twice. If it fired all 96 times a day it would add about **6,500 minutes a month** (about US$39 on GitHub, US$65 on CodeBuild medium, about US$3 on CodeBuild Lambda) [E]. It is not in the 30-day total above.

## 2. Prices used [V]

Region: eu-central-1 (`infra/aws/stack/backend.tf`, project CLAUDE.md).

AWS CodeBuild, eu-central-1, on-demand, from the public AWS Price List file `CodeBuild/current/eu-central-1/index.json`, fetched 4 Dec 2026:

| CodeBuild compute | vCPU / memory | US$ a minute |
| --- | --- | --- |
| general1.small (x86) | 2 / 3 GB | 0.005 |
| general1.medium (x86) | 4 / 7 GB | 0.010 |
| arm1.small | 2 / 3 GB | 0.00385 |
| arm1.medium | 4 / 8 GB | 0.008 |
| Lambda ARM 1 GB | per second | 0.0006 (0.00001 a second) |
| Free tier | 100 minutes general1.small, 6,000 seconds Lambda 1 GB | 0 |

GitHub ([actions runner pricing](https://docs.github.com/en/enterprise-cloud@latest/billing/reference/actions-runner-pricing), [2026 pricing changes](https://github.com/resources/insights/2026-pricing-changes-for-github-actions)):

- Public repositories: free.
- Private repositories: Linux 2-core x64 **US$0.006 a minute**, Linux 2-core arm64 US$0.005; 2,000 included minutes a month on Free, 3,000 on Team (quotas unchanged by the 2026 price change).
- Self-hosted runners (CodeBuild runners count as self-hosted): no per-minute GitHub fee today. GitHub announced US$0.002 a minute from 1 Mar 2026 and then postponed it with no new date. If it returns, add it to every CodeBuild figure.

## 3. Monthly cost per option [E]

Assumptions: CodeBuild bills each job by the minute from provisioning, so about 0.5 minute is added a job (minutes x 1.11). The 2 vCPU sizes (GitHub private runner, CodeBuild small) are assumed 30% slower than today's 4 vCPU public runner for these CPU-bound jobs (not measured). CodeBuild small has 3 GB memory, so Docs end-to-end and integration jobs may not fit. Storage, data transfer, logs and the GitHub Team seat price are not included.

| Option | Quiet month (12,500 min, Sep-Oct average) | **Last 30 days (44,879 min)** | Two-week pace (80,000 min) |
| --- | --- | --- | --- |
| Stay public, GitHub runners | 0 | **0** | 0 |
| Private, GitHub minutes (Free, same speed) | 63 | **257** | 468 |
| Private, GitHub minutes (Free, 30% slower) | 86 | **338** | 612 |
| CodeBuild x86 medium (4 vCPU, like today) | 139 | **498** | 888 |
| CodeBuild ARM medium | 111 | **399** | 710 |
| CodeBuild x86 small (30% slower, 3 GB) | 90 | **324** | 577 |
| CodeBuild ARM small (30% slower, 3 GB) | 69 | **249** | 444 |
| Add if GitHub's self-hosted fee returns | +28 | +100 | +178 |

ARM sizes need every job (Playwright, Docker image builds, Terraform) proven on ARM; the Testing images would also be built for ARM unless cross-built.

## 4. What going private changes besides cost [V]

- GitHub docs: for Free, Pro and Team, "required reviewers are only available for public repositories", and the same for wait timers; environment secrets in private repositories need Pro, Team or Enterprise. The platform workflows use environments `aws-nonprod`, `aws-prod`, `aws-nonprod-session`, `aws-nonprod-cd` and `maps-publish`, and the owner Approve step on Terraform applies is a required reviewer. Private on Free or Team would drop that gate.
- Branch protection and rulesets on private repositories need Team or higher.
- The GitHub plan of the munaxa organisation could not be read from this session (organisation endpoint blocked); the plan prices above are per GitHub's public pages.

## 5. Recommendation [R]

1. Stay public while the apps are being built: US$0 for Actions, Approve gates keep working.
2. If the code must become private, pay GitHub's own minutes (about US$250 to 350 a month at the last 30 days' pace) rather than move to CodeBuild (about US$400 to 500 for runners of today's size). CodeBuild only helps if jobs must run inside the AWS network, which none do today.
3. Before going private, decide how the owner Approve gate is kept (GitHub Enterprise, or another approval method) [O].

## Evidence

- Raw data: GitHub API, 3,673 runs and 16,714 jobs, 5 Sep to 4 Dec 2026 (fetched 4 Dec 19:40 to 19:50 UTC).
- AWS Price List `CodeBuild/current/eu-central-1/index.json` (public, no AWS credentials used; the AWS connector sign-in had expired).
- GitHub: actions runner pricing reference, 2026 pricing change page and changelog of 16 Dec 2025 (self-hosted fee postponed), deployments and environments reference.
