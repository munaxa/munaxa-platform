# Independent security review: Work speed and security fixes (14 Dec 2026)

Reviewer: independent review thread (read-only; did not build, did not merge).
Scope: the fixes Tamer picked on 14 Dec ("Everything": items 1-7, 9, 10 of
[2026-12-13-work-speed-and-access-security](../2026-12-13-work-speed-and-access-security/)).

| PR | Head reviewed | What |
| --- | --- | --- |
| munaxa-work#164 (`claude/project-thread-tcwhym`) | `6b4d2fe` | refused-credential budget (S-3), gzip JSON (P-5), vacancies endpoint, batched reads, leave policy cache, payslip memo, Home streaming, nav progress bar, /team and /me caps, nonce CSP (S-4) |
| munaxa-platform#448 (`claude/project-thread-tcwhym`) | branch head 14 Dec | work-api `TRUST_PROXY_HOPS` (S-2), `cloudflare_front` switch (S-1), runbook `infra/aws/cloudflare-front.md` |

Method: line-by-line reading of both diffs against `main`, plus the code they call into
(portal API clients, session middleware, repositories, Terraform locals). No Testing calls.

## Result

**0 Critical, 1 High, 0 Medium, 3 Low, 4 Info.** [V] = verified in code.

### H-1 The new refused-credential budget lets anyone lock every user out of the Work websites [V]

`apps/api/src/security/rate-limit.ts` now counts every 401 for a request that carried a credential
under `refused:<request.ip>`, and once that reaches `RATE_LIMIT_ANONYMOUS_IP_PER_MINUTE` (300)
it refuses **every** credentialed request from that address with 429, before the credential is checked.

- The admin, /me and /team websites call work-api on the private network
  (`WORK_API_URL = http://work-api.<namespace>:3000`, platform `work-portals.tf`, `services.tf`),
  so for all their calls `request.ip` is the website task's own address, shared by every user of
  every company.
- The websites forward any `__Host-mx_session` cookie as `Bearer` without checking it
  (`platform-session.ts`, `employee-portal/src/shell/api.ts`); a token whose `exp` cannot be read
  passes the middleware (`session-continuity.ts` `isUsable`).
- So an anonymous visitor sending about 15 admin Home loads a minute with a junk cookie (Home makes
  ~20 API calls) fills that address's budget, and every real user of that website gets errors for
  the rest of the window. No attacker is needed either: "no tenant resolved" and
  `work.session_inactive` are also 401, so a few signed-in people without a Work membership do the same.

Before this PR a junk token only cost a signature check. Recommended fix (builder's choice):
do not apply the refused budget to calls from Work's own websites (for example, no
`X-Forwarded-For` and a socket address in the VPC range), count only 401s for a bad or
unverifiable token, and/or have the websites refuse a cookie that is not a well-formed token
before calling the API. Add a test that a valid credential from the same address still passes
when that address's refused budget is full (or the address is exempt).

### L-1 Peek, then count, is not atomic [V]
`peek()` runs before the request and the count after it finishes, so many junk requests sent at
the same moment all pass the peek. Bounded by concurrency; accept or note.

### L-2 With `cloudflare_front` on, operator ranges can choose their own address [V]
The ALB keeps `operator_cidrs` open (operator host stays DNS-only, rule 30 sends `/api/auth/*` to
Identity) while Identity, Control API and Work API trust 2 hops. A request straight from an
operator range has only the ALB in front, so the second hop comes from the client's own
`X-Forwarded-For`: it can pick its address in Identity's per-IP login limiter and in logs.
Operator ranges only. Document in `cloudflare-front.md` or accept.

### L-3 Cloudflare's ranges do not prove the request came through Munaxa's zone [V]
Any Cloudflare account can point its own proxied record at the ALB and reach it from Cloudflare's
ranges, skipping Munaxa's WAF and rate rules (runbook step 6). Add a runbook step for when the
switch is turned on: a Cloudflare Transform Rule adds a secret header and an ALB rule refuses
requests without it (or Authenticated Origin Pulls). Owner step, nothing to deploy now.

### Info
- **I-1** `rate-limiter.ts`: `peek()` was inserted between the "How many keys are held" doc
  comment and `get size`; the comment now sits on `peek`.
- **I-2** `GET /organization/establishment/vacancies` still asks `filledFor` once per approved
  place (speed only). Tenant scoping (`tenant_id = $1` + RLS) and permission
  (`organization.establishment.read`, same as the per-unit read) are correct.
- **I-3** Nonce CSP: "not found" pages render without the nonce (known Next 15.5 limit, scripts
  blocked, page still shows). `style-src 'unsafe-inline'` stays.
- **I-4** Until platform#448 is applied, work-api has `TRUST_PROXY_HOPS` 0, so all mobile users
  share the ALB's address in both the anonymous and the refused budgets. Deploy work#164 together
  with or after platform#448.

## Checked and fine [V]

- **Gzip (`compression.ts`)**: JSON only, over 1 KB, only when asked, `Vary: Accept-Encoding`
  always. BREACH needs a request the browser sends with the victim's credential; work-api never
  reads cookies (only `Authorization`), so a cross-site page cannot make one.
- **Vacancies endpoint**: one tenant-scoped read of establishment lines, same arithmetic and
  permission as the per-unit posture; Home still only asks when the person holds
  `organization.hierarchy.read`, and a 403 shows nothing.
- **Batched reads**: `instancesByIds` and `countsFor` use the same `tenant_id` and `deleted_at`
  predicates as the single-row reads they replace; ids from another tenant are simply absent.
  Team leave counts are worked out after the team list is filtered, not before.
- **Leave policy cache**: created per call (`policyReadCache()` inside `withEarning`), keyed by the
  exact inputs (scopes + date, policy id), never shared across transactions, users or tenants.
- **Payslip memo**: per call; the own-employment re-check stays before any read.
- **Nonce CSP**: 128 random bits per request in all three middlewares, set on the request (so Next
  nonces its scripts) and the response; `'strict-dynamic'`, no `'unsafe-inline'` for scripts;
  portals `await connection()`, admin layout reads `headers()`, so no page is pre-built without a nonce.
  No app writes its own inline `<script>`.
- **Proxy hops**: off (now) = 1 hop, the ALB appends the real client last, so `X-Forwarded-For`
  cannot be spoofed; on = 2 hops (Cloudflare appends the real client, then the ALB), also correct.
  The ALB drops invalid headers. Turning the switch off restores exactly the two old rules.
- **UI changes** (progress bar, /team "Show all", /me preview): no new data, links built with
  `URLSearchParams` on the site's own path.

## Status

Findings sent to the builder thread. Re-check: [01-re-review.md](01-re-review.md) (H-1 fixed, 0 open C/H/M).
The reviewer does not merge work#164 or platform#448.
