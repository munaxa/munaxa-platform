# Addendum: re-review after the switch from SES to Resend

Date: 29 Nov 2026. The owner chose Resend (already used by Munaxa Docs) instead of Amazon SES.
Reviewed: munaxa-identity#37 at head `e06e0d0` (`ResendEmailTransport`) and munaxa-platform#217 at
head `72a31e7` (SES bootstrap pieces removed; the stack switch now uses Resend with the key from the
`<env>/identity` bundle). Read and review only, no AWS call. Reviews are posted on both PRs.

## Verdict

**No Critical, High or Medium findings.** This supersedes the platform#217 part of file 00 (SES).
The identity#36 findings in file 00 still describe the merged SES code, which remains available
as a transport.

| ID | Severity | PR | Finding | Recommended action |
| --- | --- | --- | --- | --- |
| R-L-1 | Low | identity#37, platform#217 | Docs and Identity may share one Resend account. A reset-request flood (bounded at 3/h per identifier, 30/h per IP) then shares Docs' sending reputation and Resend's per-account rate limit, and a 429 burst can use up the 3 attempts and revoke the link. | A sending-only key restricted to the one sending domain, per environment and separate from the Docs key. Watch bounce and complaint rates. |
| R-I-1 | Info | identity#37 | `healthy()` is always true. A revoked key shows up only as `resend:401`/`403` request failures. | Alarm on `auth.password_reset.request_failed`. |
| R-I-2 | Info | identity#37 | Reset emails (recipients' addresses) pass through a third-party processor. | Already the case for Docs. Record it in the processor list. |
| ID-L-2 | Low | (from file 00) | The recipient regex allows `,` `;` `(` `)`. It is still harmless. | Unchanged. |
| PL-L-1 | Low | (from file 00) | The service module hard-codes the nonprod boundary for task roles. This PR no longer uses a task role, so it is not reached here. | Still fix it before any prod task role. |

## What was checked [V]

1. **API key handling.** `IDENTITY_EMAIL_RESEND_API_KEY` is `secret: true` (redacted by the
   Platform config schema; problem messages name the key, never its value). It must match
   `^re_[\x21-\x7e]{16,}$`, so no whitespace or CR/LF can reach the header. It is used only in
   `Authorization: Bearer`. The endpoint is a test-only constructor option, not an environment
   setting, and `redirect: 'error'` stops the bearer header from following a redirect.
2. **Leakage.** Only `resend:<status>`, `resend:Timeout` or `resend:NetworkError` leaves the
   transport. The error response body is cancelled unread, and the exception's message or `cause`
   is never used.
3. **Enumeration on Resend failures.** Sending happens in the background job after the uniform
   202/303, as before. A permanent 4xx revokes the link at once.
4. **Header injection.** Everything goes in a JSON body. `from` comes only from configuration (the
   same address and display-name rules in Identity and in Terraform). The subject is fixed text and
   the recipient is the stored identifier. The tag value is restricted to `[A-Za-z0-9_]`. The
   `Idempotency-Key` is the service-generated message id, so a retry after a timeout is not a
   second email.
5. **IAM and secret scope.** There is no SES resource, no `OwnEmail` boundary statement and no task
   role (tested: `task_role_arn == null`). The key is an ECS `secrets` reference to a JSON key of
   the existing `<env>/identity` bundle, which the Identity execution role already reads. There is
   no new IAM permission, and the value is never in Terraform. A test asserts it is not in the plain
   environment. With `identity_email_config = null` nothing changes (tested).
6. **Lockfile.** identity#37 changes no lockfile (no SDK, one `fetch`).

## Not done

No AWS read or write. No Resend account check; the key's scope is the owner's to set when it is
issued.
