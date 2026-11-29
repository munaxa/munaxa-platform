# Self-service password reset for Munaxa sign-in

Date: 29 Nov 2026. Thread: "Enable self-service password reset". Requested by Tamer (owner):
"The reset password should be automated ... the user who forgot his password should reset it by
him self." Owner decision 10:20 UTC: **send the emails through Resend** (already used by Munaxa);
"after production will take the best practices".

Labels: **[V]** verified, **[E]** estimated, **[R]** recommended, **[U]** unverified, **[O]** owner action.

## Result

**Repository work done; nothing applied, deployed or changed in AWS, Resend or DNS.** [V]

| Piece | Where | State |
| --- | --- | --- |
| "Forgot your password?" link on the Munaxa sign-in page (English, Arabic) | munaxa-identity#36 | merged `2b1b366` |
| Amazon SES email transport (kept as an alternative, not used) | munaxa-identity#36 | merged `2b1b366` |
| **Resend email transport** (`IDENTITY_EMAIL_TRANSPORT=resend`) | munaxa-identity#37 | PR |
| Testing switch `identity_email_config` (off by default) | munaxa-platform `infra/aws/stack/identity-email.tf` (this PR) | not applied |

Once live, a person on the Identity sign-in page (Docs, Work, Control operator and School staff all
sign in there) clicks **Forgot your password?**, enters their email, gets a link valid for 30
minutes, chooses a new password, and every device is signed out. No operator is involved. What the
reset flow already guaranteed (identity#9: single-use hashed links, no account enumeration, link
never in logs, atomic completion, "your password was changed" notice) is unchanged.

## What was wrong before [V]

- Identity has had a full reset flow since identity#9 (11 Nov), but **no way to send email** in
  production, so `infra/aws/stack/services.tf` fixed `IDENTITY_PASSWORD_RESET=disabled`.
- The sign-in page had **no link** to the reset form.

## Design

### Identity

- `ResendEmailTransport` (#37): one `fetch` to `POST https://api.resend.com/emails`, no new
  dependency. Key `IDENTITY_EMAIL_RESEND_API_KEY` is a secret config field (redacted, never logged,
  never in a result). Sender from configuration only; display name restricted to header-safe ASCII.
  `Idempotency-Key` = message id. 429, 5xx, network errors and the 10 s timeout are retried (up to 3
  attempts); any other 4xx is permanent and the link is revoked at once. Only `resend:<status>` is
  kept, never the response body (it can name the recipient).
- `SesEmailTransport` (#36) stays available for a later move to SES; nothing uses it.
- Sign-in link appears only when recovery is enabled *and* can deliver.
- Local results: typecheck 5/5, config 90/90, transport and sign-in tests 14/14; #36 CI green
  including the integration suites.

### AWS (this PR)

`stack/identity-email.tf`, variable `identity_email_config` (null by default; the task definition
and bundle contract are unchanged, verified by test). Set, it adds:

- `IDENTITY_PASSWORD_RESET=enabled`, `IDENTITY_EMAIL_TRANSPORT=resend`, sender, display name
  `Munaxa`, `IDENTITY_PASSWORD_RESET_URL=https://id.test.munaxa.com/api/auth/password/reset`;
- `IDENTITY_EMAIL_RESEND_API_KEY` as a secret reference to the `munaxa-nonprod/identity` bundle at
  the pinned version (never a plain value). No task role, no SES, no bootstrap change.
- Validations refuse a header-breaking display name and use without the hardened Identity.
- Tests: 131/131 stack tests pass (4 new runs).
- Network: Identity tasks have a public address and 443 egress, so they reach api.resend.com. [V]
- ALB access logs are not configured, so reset links are not written to load-balancer logs. [V]

Sender for Testing: `no-reply@notify.munaxa.com`. `notify.munaxa.com` is the domain Docs already
sends from through Resend (`docs_mail_from_address`). [U] That it is verified in the Resend account
is inferred from Docs sending on Testing, not checked in Resend.

An earlier revision of this PR prepared Amazon SES (bootstrap SES identity, DKIM records, sandbox
request). It was dropped by the owner's decision and nothing of it was applied.

## Cost [E]

Uses the existing Resend account; a reset is two emails. No AWS cost.

## Owner steps, in order (each a yes/no; Claude does the technical work)

1. Merge munaxa-identity#37 and this PR (standing merge rule, after review). Nothing changes in
   AWS. The Identity merge publishes a new `testing-*` image automatically.
2. **[O] The Resend key for Identity.** OWNER DECISION 29 Nov 11:49 UTC (decision card): **reuse
   the Docs key.** `scripts/aws/owner/identity-resend-secret.sh copy-from-docs` (this PR, 20
   offline tests) runs in CloudShell. It reads `MAIL_RESEND_API_KEY` from the pinned `docs-api`
   version `43690bf5` inside the process. It refuses the pending placeholder or anything that is
   not `re_...`, and it writes one new `munaxa-nonprod/identity` version that adds
   `IDENTITY_EMAIL_RESEND_API_KEY`. Every other key, including the two company sign-in client
   secrets in `3a9814de` (written first by `identity-sso-secrets.sh`), is carried over byte for
   byte. The script refuses unless AWSCURRENT is `3a9814de`. Docs is only read, and nobody types or
   sees the key. The owner types `COPY` and sends Claude the `version_id` line. `add-key` and
   `replace-key` (hidden input) remain for a separate key later. The trade-off: Docs and Identity
   share one key, one rate limit and one sending reputation, so revoking it stops both.
3. **[O] Yes to the Testing pin + apply**: Identity image with #37, `identity_email_config =
   { from_address = "no-reply@mail.munaxa.com" }`, and the new bundle version. This goes into the
   same declaration and apply as the company sign-in pin (munaxa-platform#223) and the School/Work
   re-pins, with one gate for the owner. Claude prepares it and dispatches nothing without the yes.
4. Claude tests a reset end to end on Testing and reports.

## What happened next (29 Nov) [V]

- 12:25 UTC `copy-from-docs` stopped with `ABORT DOCS_VALUE_IS_NOT_A_RESEND_KEY`, and nothing was
  written. The pinned `docs-api` version still holds the placeholder, so Docs Testing has no real
  Resend key, contrary to the assumption above. The owner then created a new **sending-only** key in
  Resend for the verified domain **mail.munaxa.com** (not notify.munaxa.com) and ran `add-key`.
- 12:33 UTC: `munaxa-nonprod/identity` `6619f4e2-acbd-4f97-b499-bb9aa0f306e1` AWSCURRENT
  (`3a9814de` AWSPREVIOUS), `IDENTITY_EMAIL_RESEND_API_KEY` added, both company sign-in keys carried
  over (script read-back).
- Testing pin, which joins the combined apply after munaxa-platform#223 and #225:
  - Identity api `testing-c75c3f3` (`sha256:4f2d9a3c…`, listed in `dssl-exception.tf`). Migrate is
    unchanged, since there is no schema change since 101ef90.
  - `identity_email_config = { from_address = "no-reply@mail.munaxa.com" }`.
  - `secret_version_ids.identity` = `6619f4e2`, with the E-1 manifest and guard following.
  - `EXPECTED_BASE` in both owner scripts = `6619f4e2`.
  - `identity-sso-secrets.sh` now carries the Resend key over (review K-I-2). It no longer refuses it
    as an unknown key.
  - Declared changes: no new address. Identity, identity-bootstrap, identity-probe,
    work-demo-account and db-admin were already listed.
  - Stack tests 136/136 and owner script tests pass locally.

## Residual risks

- Recovery trusts the mailbox: whoever controls the address can reset the password. MFA, where
  enrolled, is still required at the next sign-in. A lost second factor is still an operator task.
- Review of #36 (platform#218): per-identifier limit lets anyone delay someone's reset for an hour
  (L-1); recipient check allows `,;()` in the local part (L-2). Neither blocks; both are follow-ups.
- After a reset the person signs in again from the product they came from.
- Production: the same switch with a production sender and key, when production is deployed; the
  owner plans to revisit the email provider then.
