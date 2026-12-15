# Addendum 01: live speed re-measure on Testing (15 Dec 2026)

**Asked by:** the thread that started Testing on 15 Dec (~13:45 UTC), with munaxa-work#164 and
munaxa-platform#448 applied (Work `8b741fa`, Identity `7d090d1`, work-api `TRUST_PROXY_HOPS=1`,
Cloudflare switch off). This is step 2 of "Next Testing start" in [00](00-lead-orchestrator.md).

**How.** The same way as the 14 Dec recheck
([2026-12-13 addendum 01](../2026-12-13-work-speed-and-access-security/01-live-recheck-2026-12-14.md)):
one-off Fargate tasks on the work-admin task definition (`:33`) with a command override, no secrets,
from inside AWS (eu-central-1), about 13:50-14:00 UTC. The script signed in through the app's own
sign-in as the two Testing people (manager EMP-2021-000004, employee EMP-2023-000004; one sign-in
each) and only read. Pages: median of 5 after one warm-up load. API calls: median of 5. Times are
server time inside AWS; a person in Jordan adds the network round trips.

## Pages

| Page (who) | 14 Dec median | **15 Dec median** | 15 Dec slowest | Size 14 Dec | **Size 15 Dec** |
|---|---|---|---|---|---|
| Employee home `/me` | 1.49 s | **1.01 s** (-32%) | 2.49 s | 129 KB | 129 KB |
| Employee pay `/me/pay` | 0.69 s | **0.31 s** (-56%) | 0.40 s | 75 KB | 77 KB |
| Manager home `/team` | 1.30 s | **0.81 s** (-38%) | 2.54 s | 263 KB | **209 KB** (-20%) |
| Manager opens admin home `/` (sent on to `/team`, 3 steps) | 0.71 s | 0.80 s | 2.00 s | 263 KB | 209 KB |
| Employee opens an admin page `/people` (no-access page) | 0.20 s | 0.20 s | 0.39 s | 18 KB | 19 KB |

Sizes are before compression; every page now arrives gzipped. The slowest of each set is a single
slow load among five (the others sit near the median). /me did not shrink because the Testing
employee has only short announcements (the 160-character preview only trims long ones).

**Admin Home signed in as an admin was not measured:** neither Testing person holds an admin role,
and the owner's own account was not used. The streamed Home (greeting first, figures behind grey
blocks) and the one-call open positions are covered by the admin Home test in work#164.

## API calls (signed in, median of 5)

| Call | 14 Dec median | **15 Dec median** | 15 Dec slowest | Compressed |
|---|---|---|---|---|
| `session/me` | 21 ms | 81 ms | 189 ms | no (under 1 KB) |
| my payslips | 36 ms | **17 ms** | 93 ms | gzip |
| my leave requests | 110 ms | **87 ms** | 102 ms | gzip |
| **my leave balances** | 266 ms | **88 ms** (-67%) | **405 ms** (was 696) | gzip |
| my claims | 52 ms | 82 ms | 90 ms | gzip |
| my attendance | 78 ms | **31 ms** | 76 ms | gzip |
| my announcements | 26 ms | **13 ms** | 64 ms | gzip |
| team leave requests | 60 ms | **20 ms** | 71 ms | gzip |
| team members | 65 ms | 63 ms | 83 ms | no (under 1 KB) |
| team claims | 82 ms | **26 ms** | 60 ms | gzip |
| approvals waiting for me | 13 ms | 8 ms | 68 ms | no (under 1 KB) |

Single calls in the tens of milliseconds move with noise (`session/me`, my claims); the clear gains
are leave balances (the slowest call on 14 Dec), team lists, payslips and compression (P-5 fixed live).

## Security fixes, checked live

| Check | Result |
|---|---|
| Page CSP on /me, /team, admin | `script-src` with a per-page nonce, **no `'unsafe-inline'`** (S-4 fixed live) |
| API answers 1 KB or more | `Content-Encoding: gzip` (P-5 fixed live) |
| Junk `Authorization: Bearer` from one address | **300 × 401, then 429** for the rest (320 sent); on 14 Dec 350 junk tokens were never slowed (S-3 fixed live) |
| Real employee call after 40 junk tokens | 200 (a person is not blocked by a few refused tokens) |

## Result

The employee and manager home pages answer about a third faster than on 14 Dec, `/me/pay` more than
twice as fast, and the manager home is 20% smaller. Leave balances, the slowest API call, went from
266 ms to 88 ms. The rest of the wait a user feels on Testing is the small Testing servers and the
trip from Jordan to Frankfurt: Cloudflare (off) and bigger servers (item 8, a launch decision) are
the remaining levers.
