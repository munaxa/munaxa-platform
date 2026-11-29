# Self-service password reset: independent security review

Date: 29 Nov 2026. Reviewer thread "Review self-service password reset security". Read and review only:
no code change, no AWS call.

Reviewed:

- munaxa-identity#36 at head `4fb1339` (Amazon SES email transport, "Forgot your password?" link)
- munaxa-platform#217 at head `dee255f` (SES identity, configuration set and `OwnEmail` boundary
  statement in bootstrap; Identity task role and `identity_email_config` switch in stack, off by default)

Both reviews are posted on the PRs as review comments.

## Verdict

**No Critical, High or Medium findings.** From a security standpoint both PRs may merge under the
standing rule. The Low items below are not blocking.

| ID | Severity | PR | Finding | Recommended action |
| --- | --- | --- | --- | --- |
| ID-L-1 | Low | identity#36 | The per-identifier limit (3/h) lets anyone suppress someone else's reset for an hour and invalidate their link (existing design). Bulk requests across many real addresses can raise SES bounce and complaint rates, and SES may then pause sending, which turns reset off for everyone. | CloudWatch alarms on the configuration set's reputation metrics before production. |
| ID-L-2 | Low | identity#36 | The recipient `EMAIL` regex allows `,` `;` `(` `)` in the local part. A single `@` is enforced, so it cannot redirect mail to a second address. | Tighten the recipient check, or validate identifiers when accounts are created. |
| ID-I-1 | Info | identity#36 | `SesEmailTransport.healthy()` always returns true, so an SES outage is visible only in `request_failed` logs. | A metric or alarm on that event. |
| ID-I-2 | Info | identity#36 | The token sits in the query string of the reset link (ALB/CDN logs). Already known and accepted (11 Nov). | None new. |
| PL-L-1 | Low | platform#217 (existing code) | `modules/service/main.tf:126` hard-codes the nonprod boundary for every task role. In prod the Identity task role would be refused or bounded to the nonprod `OwnEmail`, so sends fail closed. | Pass the boundary ARN per environment before reset is enabled in prod. |
| PL-I-1 | Info | platform#217 | The task role's identity ARN comes from the domain of `from_address` and is not checked against bootstrap `email_domains`. A mismatch fails closed. | An optional validation. |
| PL-I-2 | Info | platform#217 | No custom MAIL FROM domain. DMARC passes through DKIM alignment. | Acceptable. |

## What was checked [V]

1. **Account enumeration.** `PasswordRecovery.request` decides the response (availability, input
   shape, rate limits keyed by a digest of what was typed) before any account lookup. Lookup, token
   creation and the SES call run in a background job. An SES failure (suppressed, rejected, sandbox,
   throttled) is never visible to the caller: the same 202/303, the same body and no added latency.
2. **SES failure handling.** Only a regex-checked error name leaves `sesFailure` (`ses:<Name>`), never
   the SES message text, which can contain the recipient. Permanent failures make `#process` revoke
   the token it just saved. SDK retries are off. `sendEmail` makes at most 3 attempts, with a 3 s
   connect and 10 s request timeout. Logs carry only error names and correlation ids.
3. **From and header injection.** The sender comes only from configuration. The display name allows
   only printable ASCII without `"` `<` `>` `\` or line breaks (Identity config and the Terraform
   validation use the same rule). The subject is fixed text plus the configured product name. The
   recipient is the stored `account.identifier`, because Platform `PasswordResetService.request`
   passes the stored value and not the typed one. The EmailTag value is restricted to `[A-Za-z0-9_-]`.
4. **IAM scope.** The boundary statement `OwnEmail` allows `ses:SendEmail` only, on the environment's
   own domain identity and configuration set, and only for environments with an `email_domains` entry
   (nonprod by default). The task role allows the same action on the same two ARNs, with
   `StringEquals ses:FromAddress`. The display name is a separate key, `ses:FromDisplayName`. There is
   no `SendRawEmail` and no wildcard. With `identity_email_config = null` there is no task role and
   no email settings, and reset stays `disabled` (asserted by the mocked tests).
5. **Configuration set.** TLS `REQUIRE`, suppression of BOUNCE and COMPLAINT, reputation metrics on,
   Easy DKIM RSA-2048. DNS is never changed by Terraform.
6. **Lockfile.** `pnpm-lock.yaml` in identity#36 is additions only: 0 lines removed, no `@munaxa`
   entry touched, no local registry or tarball URL. All 23 new packages' `integrity` values equal
   `npm view <pkg>@<version> dist.integrity` from registry.npmjs.org (checked 29 Nov).
7. **Token lifecycle.** This is unchanged Platform and Identity code, re-checked: a 32-byte token,
   a peppered hash at rest, TTL 30 min by default and at most 1 h (configuration refuses more),
   single use through compare-and-swap `markConsumed`, binding to the password hash in force at issue,
   and older links revoked on every new request. Completion runs in one transaction with an account
   row lock, and it refuses disabled and federated (no-password) accounts.
8. **Session revocation after reset.** In the same transaction: `incrementTokenVersion` and
   `revokeCredentials`, covering every session and refresh lineage. Munaxa Work still lags until its
   access token expires (about 16.5 min), which was already accepted.
9. **Rate limiting.** 3/h per (organisation, identifier) and 30/h per client address, failing closed
   when the shared cache is unreachable. Background jobs are capped at 64 in flight.
10. **Sign-in link.** It is shown only when recovery is `available`, and `lang` comes from the closed
    language set.

## CI at review time

identity#36: `verify` and `Images` succeeded. platform#217: checks were still running at review
time (Terraform tests and lint).

## Not done

No AWS read or write. Terraform tests were not run locally; the CI of platform#217 runs them.
