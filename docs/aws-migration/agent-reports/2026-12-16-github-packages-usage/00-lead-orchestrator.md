# GitHub Packages download alert (16 Dec 2026), read-only check

Owner question: a GitHub email says the `munaxa` organisation used **0.9 GB of its 1 GB free GitHub
Packages data transfer** this month (resets 1 Jan 2027). Owner said "Yes" to checking what uses it.
Read-only. Nothing was changed: no package, visibility, budget, workflow or AWS resource.

Labels: [V] verified, [E] estimated, [U] unverified, [R] recommended, [O] owner action.

## Answer in one paragraph

Testing on AWS is **not** the cause: it pulls its app images from Amazon ECR, not from GitHub [V].
Container images on GitHub (ghcr.io) are also not billed at all today [V]. What GitHub is counting is
the **shared Munaxa design and platform code packages** (`@munaxa/*` on npm.pkg.github.com), which are
published as **private** packages from the public `munaxa-platform` repository [V]. The biggest one,
`@munaxa/platform` (the shared look: fonts, icons, themes), is **6.4 MB** per download [V], and every
app (Docs, Work, School, Control, Identity, the website) installs it [V]. About 140 such downloads
make 0.9 GB [E]. GitHub's own report does not say *who* downloaded, so the exact downloader is [U].

## What was checked

| Check | Result |
| --- | --- |
| Where Testing gets images | `infra/aws/stack/variables.tf` only accepts `<account>.dkr.ecr.eu-central-1.amazonaws.com/munaxa-<product>/<name>@sha256:...`; images are published to ECR by `publish-images-testing.yml` in each app [V]. ECR is AWS, not GitHub. |
| GitHub container images (ghcr.io) | `munaxa-identity-api`, `munaxa-work-api`, `munaxa-work-admin`, School images exist and are private (anonymous pull 401) [V]. Last pushed Sep 2026 (Identity/Work) and Oct 2026 (School) [V]. Only the old Render staging blueprints reference them. GitHub docs: "Container image storage and bandwidth for the Container registry is currently free" [V]. So they do not count. |
| npm packages | 14-16 `@munaxa/*` packages per app lockfile [V]; `publishConfig.access: "restricted"` = private [V]. Release logs: `@munaxa/platform@1.8.0` 6.4 MB (run 46626093019, 1 Dec); the 2.5.0 platform libraries 10-43 kB each (run 43285585963) [V]. |
| GitHub Actions | All runners are GitHub-hosted (96 ubuntu, 2 macOS, 1 Windows) [V]. GitHub docs: downloads by Actions are free with `GITHUB_TOKEN`, and free with a personal access token on GitHub-hosted runners [V]. December so far: Work 736 runs (98 Testing image builds, 467 CI), Platform 1,204, Identity 170, School 88, Docs 53, Control 15 [V]. If Actions downloads were counted, the 98 Work image builds alone (4 images that each install the 6.4 MB package) would be about 2.5 GB, well past what the email shows [E]; so most Actions downloads are clearly not counted. |
| Claude cloud sessions | No package token in the session; `npm view @munaxa/types` returns 401 [V]. They cannot download. |
| Billing usage API | Not reachable from this session (org billing and org package endpoints refused) [U]. |

Most likely sources of the counted 0.9 GB [E]: installs from a computer outside GitHub Actions that has
a package token (for example a local or Remote Control build, or an external builder such as Render or
Cloudflare if one was given a token), and any part of GitHub's own metering that does not treat a
download as coming from Actions. This cannot be narrowed further without GitHub's per-download data,
which GitHub does not provide.

## Cost and what to do

- Over 1 GB, GitHub bills packages data transfer per GB (community quotes of the GitHub price table:
  $0.50 per GB) [E]. At the current pace the month ends at roughly 1.5-2 GB, so **about $1 or less** [E].
- **Do not set a $0 Packages budget** [R]: it would block package downloads until 1 January, which can
  make app builds (and so Testing updates) fail.
- **Optional cheap fix (owner decision)** [R][O]: make the `@munaxa/*` npm packages public. Public
  packages are free for any download. The source code is already public in `munaxa-platform`, so nothing
  new would be exposed; downloads would still need a GitHub token (GitHub npm registry rule).
  This is a visibility change, so it waits for the owner's yes.

## Sources

- GitHub Docs, How use of GitHub Packages is measured: https://docs.github.com/en/billing/concepts/product-billing/github-packages
- GitHub Docs, Managing billing for GitHub Packages: https://docs.github.com/en/billing/managing-billing-for-github-packages
- GitHub community discussion 183054 (price table quote): https://github.com/orgs/community/discussions/183054
