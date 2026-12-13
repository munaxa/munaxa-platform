# Munaxa Work: website speed and access security audit (13 Dec 2026)

**Asked by Tamer (13 Dec 2026, 18:24 UTC):** "Check for website speed with enhancing security against
hacking or trying to access url not supposed to be access."

**Scope.** Munaxa Work: the admin website, the employee (`/me`) and manager (`/team`) websites, the
Work API, the Identity sign-in Work relies on, and the shared AWS front door in munaxa-platform
(load balancer, files bucket, server sizes). Docs, School and Control are mentioned only where the
same gap clearly applies.

**How.** Read-only code and configuration audit of `main` at munaxa-work `44f6514`, munaxa-identity
`e54e751` and munaxa-platform `c2c41f1`. **Testing was off and was not started** (owner rule), so
nothing was measured on a running system; speed items are from the code and marked [E] where they
are estimates. A local build of the websites was not possible: the shared `@munaxa/*` packages need
a GitHub Packages token this session does not have. Nothing was changed or built; no AWS call was
made. The 40+ earlier Work security reviews in this folder were read first, and their accepted or
fixed items are not repeated (see section 5).

Labels: **[V]** verified in code, **[E]** estimated, **[R]** recommended, **[O]** owner decision.

---

## 1. Verdict in plain words

- **Opening a page or link you are not allowed to see: well protected.** No Critical or High problem
  was found. Changing a number or id in an address does not show another company's or another
  employee's data, and the API refuses every action the person's role does not allow. [V]
- **The weak spot is the front door, not the rooms.** Work sits directly on the internet with no
  firewall or bot shield in front of it (Cloudflare is used for names only). Floods, scanners and
  password-guessing bots reach the servers and are handled only by the apps' own limits. This was
  known and deferred since October; it should be fixed before real customers. [V]
- **Speed: the biggest wins are a content cache in front of the site, fewer behind-the-scenes calls on
  the admin Home page, and fixing a few lists that read the database one row at a time.** The servers
  and database are Testing-sized (the smallest AWS sizes) and need to grow for production. [V]/[E]

## 2. Security findings (ranked)

| # | Rating | Finding | Status |
|---|---|---|---|
| S-1 | **Medium** | No firewall (WAF) or bot shield in front of Work; the load balancer is open to the whole internet and Cloudflare is DNS-only (grey cloud) | Known since 30 Oct, deferred; still open |
| S-2 | Low | Work API does not know the visitor's real internet address (`TRUST_PROXY_HOPS` not set for work-api) | Open since 29 Nov (follow-up F-4) |
| S-3 | Low | A fake sign-in header skips the "no sign-in" rate limit | New |
| S-4 | Low | Web pages allow inline scripts (`'unsafe-inline'` in the Content-Security-Policy) | New for Work; same in School admin and Control portal |
| S-5 | Low | Rate-limit counters live in each server's memory | New; matters only with 2+ servers |
| S-6 | Info | Every website form action accepts up to 11 MB, not only the upload forms | New |
| S-7 | Info | Website-to-API traffic inside the private network is plain HTTP | Known (WK-13, 11 Nov) |

### S-1 (Medium): no firewall or bot shield in front of Work [V]

`infra/aws/stack/edge.tf`: one internet-facing ALB, security group ingress `0.0.0.0/0` on 443/80, no
`aws_wafv2_*` resource anywhere in the repository. Every Testing host is a Cloudflare **DNS-only**
record (reports 2026-11-06, 2026-11-21), so Cloudflare does not filter anything.

What an attacker can do today: run vulnerability scanners and bots against every route, flood the
API and sign-in, and keep guessing passwords from many addresses. Each app limits this on its own
(Identity: 300 sign-ins per address per 5 minutes, 20 per typed name per 15 minutes, account
lockout; Work API: 1,000 calls per person per minute, 300 unsigned calls per address per minute),
but those limits run inside the small servers, so a flood still uses their CPU. The sign-in lockout
abuse found on 2 Dec (M-2, fixed, residual accepted) is the clearest example of what a shield would
blunt.

**Fix options [R] [O]:**
- **A. Cloudflare proxy (orange cloud)** for the Work, Identity, School and Docs hosts, plus lock the
  ALB so it accepts only Cloudflare's addresses. Brings a free basic WAF, bot fight mode, rate rules
  (paid plans for more), and the static-file cache in P-1. Caveat: the Control operator console is
  restricted by source address at the ALB; behind a proxy that rule must read Cloudflare's
  `CF-Connecting-IP` or keep the operator host DNS-only.
- **B. AWS WAF on the ALB** with the AWS managed common rules, known-bad-inputs and IP reputation
  lists, plus a rate rule on `/api/auth/*`. About US$5/month per web ACL + US$1 per rule + US$0.60 per
  million requests [E]; no DNS change.

Recommendation: A, because the same change also makes the site faster (P-1).

### S-2 (Low): Work API does not see the visitor's real address [V]

`services.tf` sets `TRUST_PROXY_HOPS = "1"` for Identity (line 183) and Control (line 413) but not
for work-api (lines 616-633). The code default is 0 (`packages/config/src/environment.ts:189`), so
Express sees the load balancer's address for every visitor. Effects: (1) all unsigned requests from
everyone share one 300-per-minute counter per load-balancer node, so one bot can make the limit
trip for everyone else's unsigned calls; (2) logs record the load balancer, not the attacker, which
weakens any investigation. **Fix:** one line, `TRUST_PROXY_HOPS = "1"` on work-api (proposed in the
29 Nov report as F-4, never applied).

### S-3 (Low): a fake sign-in header skips the unsigned-request limit [V]

`apps/api/src/security/rate-limit.ts` `carriesCredential`: any request with *any* `Authorization`
header, or any cookie named `mx_session`, skips the per-address limit, even when the value is junk.
The request is then refused with 401 by the global guard, so **no data is exposed**, but nothing
counts these refusals: a bot can send unlimited junk tokens and make the API verify each one.
**Fix:** count failed sign-in checks per address (e.g. charge the per-address bucket when token
verification fails). Small.

### S-4 (Low): pages allow inline scripts [V]

`apps/admin/security-headers.mjs` (same in `employee-portal`, `manager-portal`):
`script-src 'self' 'unsafe-inline'`. The other protections are strong (React escapes output and no Work website uses
`dangerouslySetInnerHTML`; `frame-ancestors 'none'`, `object-src 'none'`,
`base-uri 'none'`), so this is a second line of defence, not an open hole: if a cross-site scripting
bug ever appears, the browser would not block it. **Fix:** per-request nonce CSP (Next.js supports it
from middleware; the pages are already rendered per request). Medium effort.

### S-5 (Low): rate-limit counters are per server [V]

`SlidingWindowRateLimiter` keeps counters in memory. With one task per service (Testing) that is
exact; with two or more tasks in production each limit is multiplied by the number of tasks and
resets on every deploy. **Fix:** keep counters in the shared Valkey cache (Identity already uses one)
when production runs more than one Work API task.

### S-6 (Info): 11 MB body limit for every form action [V]

`apps/admin/next.config.mjs`: `experimental.serverActions.bodySizeLimit: '11mb'` applies to every
server action, not only uploads. Only signed-in callers reach a useful action, so this is a
resource-use note. Could be lowered once uploads go straight to S3 everywhere.

### S-7 (Info): plain HTTP inside the private network [V]

`WORK_API_URL = "http://work-api.<namespace>:3000"`. Traffic never leaves the private subnets and
only the website security groups may reach the API port. Already reported as WK-13 (11 Nov).

## 3. What was checked and holds (the "change the address" attacks)

| Attack | Result | Evidence |
|---|---|---|
| Change an id in the address to another **company's** record | **Blocked** [V] | Postgres row-level security with `FORCE` on all 209 Work tables (every `create table` in 68 migrations has `app_protect_table`, `workforce_user` its own policy); the app connects as `work_app` without bypass and refuses to start if it could bypass (`app_isolation_diagnostics`); tenant set per transaction (`postgres-unit-of-work.ts:56`). The two migrations that lift `FORCE` restore it in the same block. |
| Change an id to another **employee** in the same company (payslip, leave document, claim, review) | **Blocked** [V] | "Own" reads take the person from the sign-in, not from the address, and re-check the owner: `payroll.my-payslip` (`self-service-queries.ts:123-150`), leave and claim documents (`attachment.use-case.ts` own/team/doctor doors), `leave.team-request` (team from the caller), performance reviews (a manager id typed by the caller is refused, `performance/authorization.ts:56-63`). Not found answers 404, so existence is not confirmed. |
| Employee opens admin pages | **No data** [V] | Pages load their frame but every API read answers 403 and shows a "no access" state; Home sends an employee to `/me` (`apps/admin/src/app/page.tsx:125-145`). |
| API routes without a permission check | **None found** [V] | All 618 commands and queries declare a permission, checked centrally before validation (`packages/kernel/src/cqrs/pipeline.ts:131,155`), exact match only, no wildcards (`platform-grants.ts`). The 15 app-level controllers check `identity.membership.manage` or go through the same pipeline. Only `/health` is public; only `GET /health/ready` is routed from outside. OpenAPI is off in hosted Work (`OPENAPI_ENABLED = "false"`). |
| Give yourself a bigger role | **Blocked** [V] | Identity refuses self-assignment (`organisation-roles.service.ts:406`); role changes need `identity.membership.manage` with two-step when the admin has it on. |
| Guess a file link | **Blocked** [V] | Bucket private, TLS-only policy; keys `tenants/<company>/documents/<id>` checked against the signed-in company before signing; download links live 120 s and force download; upload links 5 min, one key, one type, size range (`s3-document-storage.ts`). Website file routes check the id shape, pass only listed file types, add `sandbox` CSP and `no-store`. |
| Steal or replay a session from another site | **Hard** [V] | `__Host-mx_session`, HttpOnly, Secure, SameSite=Lax; the API accepts only the `Authorization` header (no cookie), so another site cannot make the browser act on the API. |
| Known library vulnerabilities | **None** [V] | `pnpm audit --prod` on munaxa-work, 13 Dec: 0 critical, 0 high, 0 moderate, 0 low. Next 15.5.29, React 19.2.8. |
| Load balancer basics | **Good** [V] | TLS 1.2/1.3 policy, invalid headers dropped, HTTP redirects to HTTPS, unknown hosts 404, Control admin API refused at the edge. Security headers: HSTS, frame deny, nosniff, referrer policy, permissions policy. |

## 4. Speed findings (biggest wins first)

| # | Win | Finding | Effort |
|---|---|---|---|
| P-1 | **Big** | No content cache (CDN): every script, style and image comes from the Frankfurt servers through the load balancer | Small code, owner DNS step |
| P-2 | **Big (production)** | Servers and database are the smallest sizes, one copy each | Settings + monthly cost |
| P-3 | Medium-big | Admin Home makes about 20 API calls, plus one per department, per view | Medium |
| P-4 | Medium | Some lists read the database one row at a time (N+1) | Medium |
| P-5 | Medium (phones) | API answers are not compressed | Small |
| P-6 | Unknown | Nothing measured yet (Testing off, no local build) | 30 min on next Testing start |

### P-1: no content cache in front of the websites [V]

The three Next.js websites serve their own `/_next/static/*` files (fingerprinted, cacheable
forever) from 0.25-vCPU containers in eu-central-1, through the ALB, to users in Jordan. With
Cloudflare proxy (S-1 option A) these files are cached at the Amman/Middle-East edge after the
first visitor, compressed with Brotli, and never touch the servers again. Typical effect: first
page load noticeably faster, repeat loads much faster, and the servers spend their small CPU only on
pages and data [E]. Same fix as S-1.

### P-2: Testing-sized servers [V]

`infra/aws/stack/services.tf` / `work-portals.tf`: work-api 256 CPU units (0.25 vCPU) / 512 MB;
work-admin, `/me`, `/team` use the module default 0.25 vCPU / 512 MB; one task each. The database
is `db.t4g.micro` (1 GB memory, burstable CPU) shared by Identity, Control, Docs, Work and School,
with Performance Insights off (`data.tf:104,132`; `variables.tf:337`). Right for Testing cost; for
production [R]: work-api 0.5-1 vCPU / 1-2 GB with 2 tasks, websites 0.5 vCPU, database at least
`db.t4g.small`/`medium` with Performance Insights on (7 days free) so slow queries can be seen. [O]
because it changes the monthly bill.

### P-3: admin Home fan-out [V]

`apps/admin/src/app/page.tsx` loads `loadHome` + `loadHomeMore` + setup check in parallel (good), but
together they make about 20 API calls (`home/sections.tsx`, `home/waiting.ts`, `home/home-more.ts`,
`home/home-people.ts`), plus **one call per department** for "Open positions" (up to 50,
`home-people.ts:117-129`) and coverage checks in batches of 200 employees. Each call repeats the
sign-in check, membership lookup and a database transaction on the 0.25-vCPU API. **Fix [R]:** one or
two "Home summary" API calls that compute the counts in the database. Expected: Home several times
faster for a company with many departments [E].

### P-4: lists that read the database one row at a time [V]

| Where | Reads per page |
|---|---|
| Approvals waiting for me, `workflow/approval-queries.ts:65-77` | 2 extra reads per approval (up to ~100 for a page of 50) |
| Manager's team leave, `leave/self-service-queries.ts:286-301` + `leave/awaiting.ts:25-31` | one search per team member, then one read per waiting request |
| Leave balances, `leave/balance-queries.ts:99-115` | one employee read per person and one rule lookup per person and leave type |
| My payslips, `payroll/self-service-queries.ts:107-118` | 2 extra reads per payslip (up to 120) |

Fine for a 10-person company, slow for hundreds [E]. **Fix [R]:** load the related rows in one query
(`where id = any($1)`). A scan found 56 such loops in total; the four above are on pages people open
every day. Database indexes on the hot lookups that were sampled are deliberate and present (e.g.
`workflow_instance_subject_idx`, `attendance_time_event_day_idx`); no missing index was proven.

### P-5: API answers are not compressed [V]

No compression middleware in `apps/api` (`application.setup.ts`), and the ALB does not compress.
The mobile app calls the API directly (`/api/v1/*` on the Work host), so long lists (attendance,
leave, payslips) travel uncompressed over phone data. Next.js already compresses its pages. **Fix:**
add compression to the API, or let Cloudflare do it (P-1).

### Already good for speed [V]

Most admin pages render on the server (only 22 browser-side components); the map library loads only
when a map is shown (`site-map.tsx:108`); Home calls run in parallel; the repository has its own
database benchmark scripts (`pnpm measure:*`).

## 5. Not repeated (already reviewed, fixed or owner-accepted)

Sequential employee numbers and sign-in lockout (2 Dec M-2 fixed, residual accepted); two-step
optional for customers (owner, 1 Dec); no two-step for `work-extra-punch-fixes` /
`work-extra-announcements` (owner, 13 Dec); app stays signed in until Sign out (owner, 13 Dec);
geofence location retention (2 Dec M-1, owner call); every per-feature review in this folder dated
2-13 Dec 2026.

## 6. Docs, School and Control (brief)

They share the same front door, so **S-1 and P-1 apply to all of them**, and P-2 (one small
database for all five apps). The School admin and the Control portal also allow inline scripts
(S-4). They were not audited in depth.

## 7. Proposed fix list (owner picks; nothing built yet)

| # | Fix | Covers | Who |
|---|---|---|---|
| 1 | Put Cloudflare protection and caching in front of the Munaxa websites, and let the load balancer accept only Cloudflare | S-1, P-1, P-5 | Claude prepares; Tamer flips the Cloudflare switch per host |
| 2 | Tell the Work API the visitor's real address (one line) | S-2 | Claude |
| 3 | Count fake sign-in attempts against the address limit | S-3 | Claude |
| 4 | Compress API answers | P-5 | Claude |
| 5 | Faster admin Home: one summary call instead of ~20-70 | P-3 | Claude |
| 6 | Fix the four slow lists (approvals, team leave, balances, payslips) | P-4 | Claude |
| 7 | Stricter script rule (nonce CSP) on the three Work websites | S-4 | Claude |
| 8 | Production sizes for servers and database, and shared rate-limit counters | P-2, S-5 | Decide at launch (cost) |
| 9 | Measure real page speed on the next Testing start | P-6 | Claude, when Tamer starts Testing |

Items 2-4 are small and low-risk; 1 gives the biggest gain for both speed and protection.
