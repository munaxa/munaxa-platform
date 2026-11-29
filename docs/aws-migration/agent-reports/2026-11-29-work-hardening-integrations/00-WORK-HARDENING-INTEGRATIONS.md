# Munaxa Work: security headers, rate limits, email, file storage and honest website copy (29 Nov 2026)

Requested by Tamer (29 Nov 2026, 20:49 UTC): fix what the new-customer walkthrough of Munaxa Work
found, as best practice. This thread's share of the walkthrough
([`2026-11-29-work-new-customer-walkthrough/`](../2026-11-29-work-new-customer-walkthrough/)) is
**M-5** (security headers, API rate limits), **H-6** (email notifications, S3 file storage) and
**M-6** (website copy). Jordan payroll moved to its own thread, "Build Jordan payroll tax engine". Repository work only: **nothing deployed, AWS, Testing, DNS
and secrets untouched.**

Labels: **[V]** verified by running it, **[C]** confirmed by reading the code, **[U]** not verified.

## In plain words

- **M-5 fixed in code.** Every Work API answer now carries strict security headers and no
  `X-Powered-By: Express`. The API limits each signed-in person to 1,000 requests a minute and
  anonymous callers to 300 a minute per address, answering "429 Too Many Requests" beyond that.
  The Work admin pages now send a Content-Security-Policy, refuse to be framed, and insist on HTTPS
  in production. [V]
- **H-6 email: built, off by default.** When a deployment turns it on, Work emails the approver
  when an approval step becomes overdue, through Amazon SES, in Arabic or English, to the business
  email in their Work profile. The email says only that something is waiting and links to Work: no
  HR content travels by email. [V locally with a fake SES; real SES not used]
- **H-6 file storage: built, off by default.** Contracts and ID copies can now be stored in a
  private S3 bucket. Each company's files sit under its own folder and Work never signs a link to
  another company's file. Uploads go straight from the browser to S3 with a 5-minute, one-file
  permit. [V locally with presigning; no bucket used]
- **Jordan payroll: handed over.** A Jordan scaffold with no figures was written, then reverted from
  this PR when Jordan payroll got its own thread ("Build Jordan payroll tax engine"); that thread
  has the commit. Nothing in payroll changed here.
- **M-6 website: PR ready, not merged.** The Work page and the product summary no longer promise
  expense claims, e-signature, payslip self-service, reports and exports, check-ins, "privacy mode",
  audited pay views or MFA as standard. **Merging that PR redeploys munaxa.com automatically, so it
  needs your yes.**

## What changed, with links

| Repo | PR | What | State |
|---|---|---|---|
| munaxa-work | [#65](https://github.com/munaxa/munaxa-work/pull/65) | M-5 headers and rate limits; H-6 SES email, S3 storage, upload slots | merged under the standing rule once CI is green |
| munaxa | [#274](https://github.com/munaxa/munaxa/pull/274) | M-6 Work copy trimmed to what ships | **open, needs owner yes** (merge deploys munaxa.com) |
| munaxa-platform | this report | report and index line | merged with this report |

### M-5 security headers and rate limits (munaxa-work)

- `apps/api/src/security/security-headers.ts`: the `@munaxa/security` `apiSecurityHeaders()`
  policy, written out because the Work lockfile cannot gain a new `@munaxa/*` package without the
  GitHub Packages registry (the session token is refused there). A test pins every value.
  `content-security-policy: default-src 'none'; frame-ancestors 'none'; base-uri 'none'`,
  `x-frame-options: DENY`, `x-content-type-options: nosniff`, `referrer-policy: no-referrer`,
  `cross-origin-resource-policy` and `-opener-policy: same-origin`, `cache-control: no-store`,
  `x-xss-protection: 0`; HSTS one year with subdomains in production only (not `preload`). The
  OpenAPI page gets a page CSP that still forbids framing, plugins, `<base>` and foreign scripts.
- `apps/api/src/security/rate-limit.ts`, `rate-limiter.ts`: sliding-window counters (two fixed
  windows, weighted), bounded at 50,000 keys with least-recently-used eviction.
  - **Per signed-in person** (`RATE_LIMIT_USER_PER_MINUTE`, default 1,000), keyed on the Platform
    account, checked as a global guard after authentication.
  - **Per address for requests with no credential** (`RATE_LIMIT_ANONYMOUS_IP_PER_MINUTE`, default
    300), before authentication, so a flood never reaches Identity's session check.
  - Why credentialed calls are not limited by address: the Work admin calls the API from its own
    server for every signed-in person, so one address can be the whole company.
  - `/health` is exempt (load balancer and container probes). Answers are Problem Details 429 with
    `Retry-After` and `RateLimit-*` headers.
  - `TRUST_PROXY_HOPS` (default 0, same meaning as Identity's): with 0 a client-sent
    `X-Forwarded-For` is ignored, so nobody can pick their own bucket. [V test]
  - `RATE_LIMIT_ENABLED=false` exists for a developer load test and is refused in production.
  - Limits are per process. Testing runs one API task; with N tasks the effective ceiling is N
    times the limit. The store sits behind an interface so the shared Valkey Identity uses can
    replace it later.
- `apps/admin/security-headers.mjs` + `next.config.mjs` `headers()`: CSP `default-src 'self'`,
  `script-src 'self' 'unsafe-inline'` (the App Router streams inline scripts; a nonce is the next
  step and needs every page dynamic), no `unsafe-eval` in production, `connect-src 'self'`,
  `frame-ancestors/object-src/base-uri 'none'`, `upgrade-insecure-requests`; `X-Frame-Options DENY`,
  nosniff, `Referrer-Policy strict-origin-when-cross-origin`, COOP/CORP same-origin,
  Permissions-Policy with every sensor off, HSTS in production. `tooling/smoke/admin-built-app.mjs`
  gains a `security-headers` check that CI runs against the production build.
  `poweredByHeader: false` was already set.

### H-6 email notifications (munaxa-work)

- `apps/api/src/integrations/delivering-notification-port.ts`: implements the kernel's
  `NotificationPort`. Per recipient: address lookup, template in their language, send, log the
  outcome by identifiers only (address and content never logged). Failures are logged, never
  thrown into the business action that already committed. A repeated `idempotencyKey` is
  suppressed in-process (on top of the Workflow reminder's own database claim).
- `packages/modules/identity/src/infrastructure/notification-address-book.ts`: the member's
  `business_email` and preferred language from their profile **in the tenant in context**, active
  memberships only; tenant scoped by row-level security and by an explicit `tenant_id` predicate.
  Five integration tests against real PostgreSQL (other tenant, no email, ended membership). [V]
- `notification-templates.ts`: only written templates are sent; an unknown template is logged as
  `no-template` and not sent. Today: `workflow.step.reminder` in English and Arabic, linking to
  `WORK_PUBLIC_URL/approvals`. No ids, names or reasons in the body.
- `email-transport.ts`: `SesEmailTransport` (SES API v2 `SendEmail`, task-role credentials, UTF-8
  plain text, `template` and `correlation` tags, optional configuration set; provider errors
  reported by name only), and `LoggingEmailTransport` for a developer machine (refused in
  production).
- **Where it is wired, and where deliberately not.** Workflow's reminder notifies **after** its
  transaction commits, so delivery is safe there. Learning (`learning.assignment.created`) and
  Performance (`performance.reviewer.invited`, `performance.goal-category.changed`) raise their
  intents **inside** a transaction; emailing from there would send mail for work that might then
  roll back. They stay on the recording port until a transactional outbox exists (follow-up F-3).
  Leave raises no notification today; the self-service thread is adding leave routing and can use
  the same port after commit.

### H-6 document storage (munaxa-work)

- `apps/api/src/integrations/s3-document-storage.ts` implements the Documents `StorageAccessPort`:
  - keys `tenants/<tenant>/documents/<uuidv7>`, minted by Work, never chosen by a caller;
  - `signedUrl` signs a GET **only** for a key under the current tenant's prefix, forces
    `Content-Disposition: attachment`, lifetime from the module (300 s); a key from another
    tenant or outside the layout gets no URL (tests);
  - `uploadSlot` returns a presigned **POST** policy fixed to that key, the declared media type,
    `content-length-range 1..DOCUMENTS_MAX_UPLOAD_BYTES` (25 MiB default) and required server-side
    encryption (`aws:kms` with `DOCUMENTS_S3_KMS_KEY_ID`, otherwise `AES256`), valid 5 minutes.
- New command `documents.request-upload-slot` (permission `document.manage`, writes nothing) and
  route `POST /api/v1/documents/upload-slots` (`docs/api/openapi.json` regenerated). Without
  storage it answers `{ "available": false }` and nothing else.
- Unchanged and still true: the Documents module never sees file bytes, `hashVerified` stays
  false, every download attempt is recorded in the access trail.

### Jordan payroll (handed over)

A `packages/country-packs` scaffold (pack shape, a registry that refuses a "verified" pack without
sources, golden cases and sign-off, and a Jordan pack with six open questions and no figures) was
committed as `c7b3a18` and reverted in `4997e77` after Jordan payroll moved to its own thread. The
PR leaves `packages/country-packs` identical to main; the commit stays in the branch history for
that thread to reuse. Payroll still runs with `noCountryRules`.

### M-6 website copy (munaxa)

`apps/web/src/app/(work)/work/page.tsx`, `apps/web/src/lib/product-copy.ts`,
`apps/web/src/components/mocks/work.tsx`. Removed: expense claims, e-signature, payslip
self-service, reports and exports, "check-ins" and 1:1 notes, "privacy mode", "every view of pay
data is audited", "single sign-on with MFA ... comes standard", "hash-chained audit trail",
"encryption with key rotation", "close payroll in hours", "payroll by exception", "0 spreadsheets",
"overtime checked automatically", "approval chains that follow your org structure". Added only
what the code has: legal entities, Arabic and English names, documents with expiry and
verification, schedules and rest days, training, letters, assets, traceable payroll lines, and the
statement that country statutory rules arrive once a specialist verifies them. [C]

## How it was tested

- Base commits: munaxa-work `60065ed`, munaxa-platform `fe87b37`, munaxa `9a48a95`.
- Shared `@munaxa/*` packages built from munaxa-platform `fe87b37` source and installed with
  temporary overrides (GitHub Packages refuses the session token); `package.json` and the lockfile
  were restored before committing. The lockfile change that adds `@aws-sdk/client-s3`,
  `client-sesv2`, `s3-presigned-post` and `s3-request-presigner` 3.1179.0 was produced by
  `pnpm install --lockfile-only` against a metadata-only stand-in for the `@munaxa` scope that
  served the **existing** lockfile entries unchanged: the diff only adds lines, no `@munaxa` line
  changed. CI's `--frozen-lockfile` install against the real registry is the proof.
- Local PostgreSQL 16 with all Work migrations.
- Results [V]: full monorepo `pnpm test`: 6,027 of 6,028 passed on the first run; the one failure
  was a source-text assertion in `workflow.composition.spec.ts` that read `identity.module.ts` after
  the provider moved out of it. It now reads the new provider file and passes (10 of 10). Packages
  the stopped run had not reached were then run (`country-packs` 7 of 7, others have no tests).
  `node scripts/run-node-tests.mjs`: 126 of 126. `pnpm standards`, eslint, prettier and the
  OpenAPI check pass. Admin built-app smoke tests: 15 of 15. CI on the PRs is linked above.
- Not run here: real SES or S3 calls, the browser upload to S3, CI's Docker image scan.

## What the owner needs to decide or do (later, nothing is blocked tonight)

1. **Website (M-6):** yes or no to merging [munaxa#274](https://github.com/munaxa/munaxa/pull/274) (CI green). Merging redeploys munaxa.com.
2. **Turning email and storage on in Testing** is an AWS change and comes as its own plan
   (F-1, F-2 below) for your approval. Nothing here changes Testing until then.

## Follow-ups (not done here)

| ID | What | Where |
|---|---|---|
| F-1 | Testing S3 bucket for Work documents: block all public access, TLS-only and SSE-KMS bucket policy, CORS for `https://work.test.munaxa.com` POST, lifecycle rule expiring objects under `tenants/*/documents/` that no version names (or a 1-day rule on an `uploads/` prefix), `s3:PutObject`/`GetObject` on `tenants/*` for the work-api task role only; env `DOCUMENTS_STORAGE=s3`, `DOCUMENTS_S3_BUCKET`, `DOCUMENTS_S3_KMS_KEY_ID`. | munaxa-platform infra, owner approval |
| F-2 | SES for Work: sending identity (the domain Identity's password reset already uses), `ses:SendEmail` scoped to that identity for the work-api task role, configuration set for bounces; env `NOTIFICATIONS_EMAIL_TRANSPORT=ses`, `NOTIFICATIONS_EMAIL_FROM`, `WORK_PUBLIC_URL=https://work.test.munaxa.com`. | munaxa-platform infra, owner approval |
| F-3 | Transactional outbox so Learning and Performance (and any in-transaction notifier) can deliver after commit. | munaxa-work |
| F-4 | `TRUST_PROXY_HOPS=1` on work-api in the stack (behind the ALB), as Identity has, so anonymous limits key on the client and not the balancer. | munaxa-platform infra |
| F-5 | Admin CSP: per-request nonce to drop `'unsafe-inline'` from `script-src`; add the bucket origin to `connect-src` when the upload screen lands. | munaxa-work |
| F-6 | Replace the in-process rate-limit store with the shared Valkey when Work runs more than one task; adopt `@munaxa/security` directly once the lockfile can be refreshed against GitHub Packages. | munaxa-work |
| F-7 | Self-service portals' `next.config.mjs` headers: owned by the "Build Work self-service portals" thread, which will reuse `apps/admin/security-headers.mjs`. | munaxa-work |
