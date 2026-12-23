# 23 Dec 2026: plan to clean the 7 Munaxa repos (read-only, nothing removed)

Owner ask (Tamer, 23 Dec 19:50 UTC): clean the repos of reports, social images and anything not
production or testing code. Follow-ups: "delete not move", "also the unused PRs and branches",
"be careful not to delete needed". This report is the plan only. **No file, branch or PR was
deleted, moved or changed.** Main checked at: munaxa f5d8616, control cef2bed, docs 462865b,
identity 3308fb1, platform adb8a0f, school 5874fb3, work f8cb991.

How "still needed" was checked [V]: for every candidate, searched the rest of the repo for its path
(build files, CI workflows, tests, scripts, app and website code, READMEs). A match only in a code
comment or a report is noted, not counted as a use.

## Two facts that shape the plan [V]

1. **All 7 repos are public.** Anyone can read every report and picture today.
2. **Deleting a file removes it from the current code, not from Git history.** Old commits still
   hold it and it can still be opened by anyone who knows where to look, and download size barely
   changes (munaxa-platform history is about 190 MB). Only a history rewrite removes it for good,
   which breaks every existing link and every open branch. Not recommended unless something private
   must be erased.

## munaxa-platform (biggest: 216 MB of 222 MB is the reports folder)

| What | Size | Plan | Why |
|---|---|---|---|
| Report pictures, videos, PDFs in `docs/aws-migration/agent-reports/` | 206 MB, 586 files | Delete | Owner review screenshots only; nothing reads them |
| Report text in the same folder | 10.7 MB, 1,204 files, 331 folders | **Owner choice** (below) | Standing rule: reports must be on GitHub for ChatGPT |
| 3 report folders read by a CI test (`scripts/aws/connector/test_task_guard.py`): `2026-11-11-identity-final-operator-runbook`, `2026-11-11-identity-first-session-operator-checklist`, `2026-11-14-identity-stage-e-blockers-remediation` | small | Keep | Deleting them fails the AWS Terraform workflow test |
| `docs/security/` (4 reports, 20 Nov) | 74 KB | Delete with the reports | Reports; only linked from other reports |
| `docs/reports/platform-ci-docs-only-pr.md` | 11 KB | Delete | Named only in a ci.yml comment |
| `packages/platform/assets/*/social/og-default.png` | small | Keep | Link-preview images the apps use |
| `docs/security-platform/`, `infra/`, `scripts/`, `packages/` | | Keep | Package docs, infrastructure, owner scripts |

Comments in `infra/aws/*.md` and 3 owner scripts point at report folders as evidence. They keep
working only if those folders stay; otherwise the comments become dead links (no build effect).

## munaxa-school

| What | Size | Plan | Why |
|---|---|---|---|
| `MunaxaPrompts/` (23 old build prompts + 1 PDF) | 2.3 MB | Delete | Named only in README |
| `docs/archive/` (23 old reports), `docs/phases/` (15) | 235 KB | Delete | Named only in READMEs |
| `docs/marketing/munaxa-social-creative-concepts.md` | 52 KB | Delete | Social post ideas, nothing uses it |
| `render.yaml` (old Render.com staging) | 5 KB | Delete | Hosting moved to AWS; nothing uses it |
| `docs/design-system/` logos | 4 MB | Keep | `scripts/gen-icons.py` makes the app icons from them |
| `munaxademo/` | 0.5 MB | Keep | The live public demo; a workflow deploys it to Cloudflare |
| `docs/integrations/jofotara/` (e-invoicing analysis + 2 official PDFs) | 2.6 MB | Keep | E-invoicing code points to it |
| `docs/ops`, `docs/security`, `docs/architecture`, `docs/domains`, `docs/ux` | | Keep | Runbooks, deployment gates, design rules |

## munaxa-docs

| What | Size | Plan | Why |
|---|---|---|---|
| `docs/reports/` (121 phase reports) | 2.3 MB | Delete | Only named in comments and READMEs |
| `prompts/` (24 old build prompts) | 81 KB | Delete | Only in README and `.dockerignore` |
| `HANDOVER.md`, `docs/ui/phase-5.2-accessibility-report.md` | 25 KB | Delete | Old hand-over notes |
| `docs/architecture/` (ADRs), `docs/operations/`, `docs/security/` | | Keep | Tests and lint rules cite the ADRs; runbooks |
| `docs/templates/drawing/` (A1/A3 drawing templates) | 135 KB | Keep | Product templates, not a report |

## munaxa-work

| What | Size | Plan | Why |
|---|---|---|---|
| `docs/verification/` (115 phase reports) | 3.2 MB | Delete, except `dependency-advisories.md` | Reports; the advisories file records accepted security exceptions |
| `docs/launch-readiness/` (22 audit reports, 23-24 Nov) | 268 KB | Delete | Reports |
| `work/work prompts/` (42 old build prompts) | 229 KB | Delete | Nothing uses them |
| `docs/ROADMAP_ANALYSIS.md`, `docs/PHASES.md` | small | Delete | Old planning notes |
| `docs/MASTER_INSTRUCTIONS.md`, `docs/adr/`, `docs/ENGINEERING_STANDARDS.md` | | Keep | The architecture check script and lint rules cite them |
| `docs/api/openapi.json` | 0.7 MB | Keep | CI fails if it drifts from the code |
| `apps/connector/installer/brand/*.bmp` | 4 MB | Keep | Pictures inside the Windows installer |
| `apps/mobile/fastlane/` store texts | | Keep | App store listing |

## munaxa-identity, munaxa-control, munaxa (website)

Nothing to delete. `artifacts/*.json` in Identity and Control are permission lists that seed scripts
and CI read. Every image in the website repo is used by a page or the sitemap.

## Pull requests (14 open) [V]

| Repo | PRs | Plan |
|---|---|---|
| control #9, #13, #17; docs #182; identity #19, #24; work #32, #35 | 8 drafts from 12-24 Nov (OpenSSL D-SSL and package token) | Close: the real OpenSSL fix shipped 1 Dec; token change overtaken |
| school #29 | draft 21 Nov, School sign-in switch | Close: replaced by Munaxa sign-in (26 Nov onward) |
| platform #398, #404, #466, #572 | 4 report-only PRs | Depends on the report choice: merge if reports stay, close if reports are deleted |
| platform #459 | Work marketing PDF pages report | Owner said 14 Dec not to merge; close (the PDF itself is in the project files) |

## Branches (587 besides main) [V]

| Kind | Count | Plan |
|---|---|---|
| Branch of a merged PR, no later commits | 535 | Delete (safe; GitHub can restore a deleted branch from its PR page) |
| Branch of an open PR | 14 | Goes with the PR decision above |
| Merged, then more commits pushed | 5 | Delete; checked list kept here |
| Closed PR never merged, or never had a PR | 25 | Delete, after one more look that none is today's work |
| Branches touched in the last 2 days | | Leave until their threads finish |

Setting to stop this coming back: turn on "Automatically delete head branches" in all 7 repos
(it is off in all 7 today).

## Private or sensitive content found (public today) [V]

- A real employee's salary figures from the accountant's payslip (no name) in
  `2026-12-18-work-payslip-1871` and `2026-12-12-*` payroll reports.
- Business notes: company not yet registered, AWS credits applications and funding status,
  proposed prices and competitor prices, owner sign-in email addresses, AWS account number.
- Real site details from the fingerprint test (antivirus product on the site PC, counts of punches);
  no names or punch times.
- No passwords, keys, IBANs or phone numbers found by search.

Deleting these from the current files hides them from normal browsing but not from history.

## Owner choices

1. Report text in munaxa-platform: (a) keep it and keep saving reports there (ChatGPT keeps
   reading); delete only pictures and the old reports in the other repos [R]; (b) delete it too and
   change the standing report rule (ChatGPT then has no GitHub copy).
2. Branches: delete the 535 merged ones now and turn on auto-delete [R].
3. Old draft PRs: close the 9 drafts [R].
4. History: leave it [R], unless the private items above must be erased (then a history rewrite,
   which breaks links).
