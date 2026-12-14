# Work speed and access security fixes (14 Dec 2026)

**Owner pick (Tamer, 14 Dec 07:04 UTC):** "Everything 1-7 and 9" from the 13 Dec audit
([2026-12-13-work-speed-and-access-security](../2026-12-13-work-speed-and-access-security/)), plus
item 10 ("show the new tab at once", from his note that tab changes on the website feel slow).
Item 8 (bigger servers) stays a launch decision.

**Code:** munaxa-work#164 (branch `claude/project-thread-tcwhym`) and munaxa-platform#448 (this
PR, which also carries this report). **Independent review:**
[2026-12-14-work-speed-security-fixes-review](../2026-12-14-work-speed-security-fixes-review/):
0 C, 1 H (fixed), 0 M, 3 L (1 accepted, 2 documented), 4 Info; re-review 0 open C/H/M.
**Not deployed.** Testing was stopped by the owner at ~08:10 UTC.

## What was built

| #   | Audit finding                          | What changed                                                                                                                                                                                                                                                       | Where                                                    |
| --- | -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | -------------------------------------------------------- |
| 1   | S-1 no shield, P-1 no cache            | `cloudflare_front` switch, **off**: on, the ALB takes 80/443 only from Cloudflare's 15 IPv4 ranges plus `operator_cidrs`, and Identity, Control API and Work API trust 2 proxy hops. Owner runbook with the order of steps.                                          | platform `infra/aws/stack/edge.tf`, `cloudflare-front.md` |
| 2   | S-2 work-api sees the ALB's address    | work-api gets `TRUST_PROXY_HOPS` (1 now, 2 with Cloudflare).                                                                                                                                                                                                        | platform `services.tf`                                    |
| 3   | S-3 junk Bearer skips the limit        | A credential refused with 401 counts against a per-address budget (300/min) on calls through the load balancer; once used up, 429 before the handler runs. Work's own websites (in-network, no `X-Forwarded-For`) are left alone (review H-1).                       | work `apps/api/src/security/rate-limit.ts`               |
| 4   | P-5 API answers not compressed         | JSON and problem+json of 1 KB or more gzipped when asked; `Vary: Accept-Encoding`. No BREACH exposure: the API reads a bearer header, not a cookie.                                                                                                                 | work `apps/api/src/security/compression.ts`              |
| 5   | P-3 admin Home fan-out                 | New `GET /organization/establishment/vacancies` replaces one establishment read per unit; reads that do not need the workforce start with it; greeting and quick actions show at once, figures stream in behind grey blocks.                                         | work organization module, `apps/admin/src/app/page.tsx`  |
| 6   | P-4 one-row-at-a-time lists            | Leave balances cache policy reads per request; approval queue reads a page of approvals in one query; team leave counts decisions in one grouped query; my payslips read a shared run/period once.                                                                   | work leave, workflow, payroll modules                    |
| 7   | S-4 `'unsafe-inline'` scripts          | Admin, /me and /team send a per-page policy `script-src 'self' 'nonce-…' 'strict-dynamic'`; Next puts the nonce on its scripts. Checked on a scratch Next 15.5.29 build. Portal layouts render per request.                                                       | work `apps/*/src/middleware.ts`, `shell/content-security.ts` |
| 9   | P-7 large home pages                   | /team shows the first 10 waiting items with "Show all", other lists 10 (were 30/20); /me announcement previews send 160 characters.                                                                                                                                 | work manager-portal, employee-portal                     |
| 10  | Tab change feels slow                  | A thin bar and a faded page the moment an admin link is pressed, until the new page arrives. Not `loading.tsx`: under Next 15.5 it swallows form-save redirects.                                                                                                   | work `apps/admin/src/shell/navigation-pending.tsx`       |

## Known limits

- Next 15.5 renders not-found answers without the nonce, so their scripts do not run (the page and
  its links still work).
- Cloudflare's free certificate does not cover `*.test.munaxa.com` (two levels down): Testing needs
  Advanced Certificate Manager (about USD 10 a month), or the switch is used for Production only.
- With Cloudflare on, any Cloudflare customer can still reach the ALB; a secret header or ALB mutual
  TLS is the next step (review L-3). Operator ranges can choose their address with
  `X-Forwarded-For` when the switch is on (review L-2).
- Speed gains are not measured: Testing was down when this finished. Measure at the next start.

## Next Testing start

1. Owner **Approve** on the nonprod apply (`envs/nonprod.expected-changes.json`: work-api task
   definition replaced, nothing else). Deploy work#164 with or after it (review I-4).
2. Measure /me, /team and admin Home load times against the 14 Dec figures.
3. Cloudflare stays off until the owner decides (certificate choice above), then the runbook.
