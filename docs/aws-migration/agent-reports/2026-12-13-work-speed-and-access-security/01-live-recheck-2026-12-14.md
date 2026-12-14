# Addendum 01: live recheck on Testing (14 Dec 2026)

**Asked by Tamer:** "Start test and don't forget to check the speed and security" (14 Dec 2026,
05:35 UTC). Testing was brought up by the thread "Start Testing for owner test": Work `203bc5a`,
Identity `e54e751`.

**How.** This session's network cannot reach `*.test.munaxa.com`, so two one-off Fargate tasks ran a
small Node script from inside AWS (eu-central-1). They used the work-admin task definition with a
command override, the work-admin security group and no secrets, at about 06:40 and 06:47 UTC. The
script signed in through the app's own sign-in (`/api/auth/native/password`) as the two Testing
people (manager EMP-2021-000004, employee EMP-2023-000004; one sign-in each, no wrong passwords) and
then only read: no record was changed. CloudWatch ALB and ECS metrics cover 06:00-09:00 UTC (they
include Tamer's own use and the two probes). Times are measured **inside AWS**, so a user in Jordan
adds the network round trips (about 60-80 ms each, several per page [E]).

## 1. Security: the audit findings, checked live

| Check | Result | Matches the audit? |
|---|---|---|
| Employee opens the manager's payslip by its id | **404** (the manager gets 200) | Yes: blocked |
| Employee opens the manager's leave request: own view / team view / its document | **404 / 403 / 404** | Yes: blocked |
| Manager opens his report's leave request in the team view | 200 (allowed, as designed) | Yes |
| Employee calls admin API: people, payroll runs, pay dashboard, Work roles, all claims, documents | **403** on every one | Yes: blocked |
| Employee opens admin pages (`/people`) | Page frame only (18 KB), no data | Yes |
| Employee sends another company's id in the tenant header | **401**, does not confirm the company exists | Yes |
| API documentation page `/api/v1/docs` | 404 (off) | Yes |
| `/health` (detailed) | not routed to the API (goes to the website); only `/health/ready` answers | Yes |
| Security headers on pages and API | HSTS, frame DENY, nosniff, `no-store`; API CSP `default-src 'none'` | Yes |
| Page CSP | `script-src 'self' 'unsafe-inline'` | **S-4 confirmed** |
| 350 requests with a junk `Authorization: Bearer junk` | **350 × 401, never 429** | **S-3 confirmed**: junk tokens are never slowed down |
| 330 requests with no sign-in from one client | 300 × 401, then **429** for the rest; the counter said 300 for the whole API | **S-2 confirmed**: one client used up the shared counter of a load-balancer address, so for that minute every other unsigned visitor arriving through that address is refused too. In the first probe 320 such requests were spread over the load balancer's two addresses and none were refused. |
| No firewall in front | Unchanged (DNS-only, no WAF) | **S-1** still open |

**No new security finding.** All four access findings (S-1 to S-4) behave on the live system as the
code audit said.

## 2. Speed: what was measured

### Pages (server time inside AWS, median of 4; the person in Jordan waits longer)

| Page (who) | Median | Slowest | Page size (unzipped) |
|---|---|---|---|
| Employee home `/me` | **1.49 s** | 1.67 s | 129 KB |
| Employee pay `/me/pay` | 0.69 s | 0.98 s | 75 KB |
| Manager home `/team` | **1.30 s** | **2.18 s** | **263 KB** |
| Manager opens admin home `/` (sent on to `/team`, 3 steps) | 0.71 s | 0.80 s | 263 KB |
| Employee opens an admin page `/people` (no-access page) | 0.20 s | 0.27 s | 18 KB |

ALB, 06:00-09:00 UTC (all traffic, including Tamer's own test):

| Service | p50 | p90 | p99 | Requests |
|---|---|---|---|---|
| Work admin website | 0.005 s | 0.63 s | **5.59 s** | 88 |
| Employee website `/me` | 0.008 s | 0.85 s | 1.47 s | 24 |
| Manager website `/team` | 0.003 s | 0.66 s | 2.04 s | 23 |
| Work API | 0.002 s | 0.05 s | 0.14 s | 1,075 |
| Identity | 0.05 s | 0.18 s | 0.33 s | 29 |

ECS CPU in the same window: **work-api reached 99.7 % of its 0.25 vCPU** in its busiest minute
(average over minutes up to 37 %); work-admin up to 52 %; manager website up to 53 %.

### API calls (signed in, median of 5)

| Call | Median | Slowest | Size |
|---|---|---|---|
| `session/me` | 21 ms | 252 ms | 0.9 KB |
| my payslips | 36 ms | 73 ms | 1.5 KB |
| my leave requests | 110 ms | 170 ms | 15 KB |
| **my leave balances** | **266 ms** | **696 ms** | 1.5 KB |
| my claims | 52 ms | 149 ms | 7 KB |
| my attendance | 78 ms | 171 ms | 4.6 KB |
| my announcements | 26 ms | 43 ms | 3.6 KB |
| team leave requests | 60 ms | 93 ms | 12 KB |
| team members | 65 ms | 121 ms | 0.2 KB |
| team claims | 82 ms | 101 ms | 7 KB |
| approvals waiting for me | 13 ms | 53 ms | 0 items |
| Sign-in (app) | 186-353 ms | | |

Every API answer came back **uncompressed** (`content-encoding` none, even for the 15 KB list):
**P-5 confirmed**. Script and style files are cached for a year (`public, max-age=31536000,
immutable`), which is right; the probe saw a compression header on only 1 of the 9 files of `/me`
(113 KB unzipped). With a CDN in front (P-1) they would be compressed and served from near Jordan.

### What this means

1. **The websites, not the API, are slow.** Single API calls are fast (most under 110 ms). The
   pages take 0.7-1.5 s on the server because each one makes many API calls and then sends a large
   page: the manager home is 263 KB before compression. Admin p99 5.6 s shows the slowest admin
   pages Tamer opened this morning. This supports **P-3** (fewer calls per page) and adds **P-7**
   below.
2. **Leave balances is the slowest API call** (266 ms median, 696 ms slowest for one person), which
   matches the one-row-at-a-time reading found in the code (**P-4**). It grows with the number of
   leave types and people.
3. **The 0.25-vCPU API was at full CPU in its busiest minute** with one tester and two probes, so
   **P-2** (bigger servers for production) is confirmed.

### New speed finding

| # | Win | Finding |
|---|---|---|
| P-7 | Medium | The employee home (129 KB) and the manager home (263 KB) send very large pages. Likely cause [E]: Next.js sends the page twice, once as HTML and once as data for the browser, so long lists on the home pages count double. Fix [R]: show fewer items on the home pages (counts and the first few, with "See all"), and trim fields the page does not show. |

## 3. Fix list (unchanged, plus P-7; owner picks)

| # | Fix | Live evidence |
|---|---|---|
| 1 | Cloudflare protection and cache in front of the websites, load balancer accepts only Cloudflare | No shield (S-1); static files not served near Jordan (P-1) |
| 2 | Work API sees each visitor's real address (one line) | One client blocked all unsigned visitors on that address for a minute (S-2) |
| 3 | Count junk sign-in tokens against the address limit | 350 junk tokens, never slowed (S-3) |
| 4 | Compress API answers | Every API answer uncompressed (P-5) |
| 5 | Faster admin Home (one summary call) | Admin p99 5.6 s; pages 0.7-1.5 s (P-3) |
| 6 | Fix slow lists, starting with leave balances | Balances 266-696 ms (P-4) |
| 7 | Stricter script rule (nonce CSP) | `'unsafe-inline'` live (S-4) |
| 8 | Production server and database sizes | API at 99.7 % CPU (P-2) |
| 9 | Smaller employee and manager home pages | 129 KB and 263 KB pages (P-7) |

Nothing was built. Testing was not changed apart from the two finished one-off probe tasks.
