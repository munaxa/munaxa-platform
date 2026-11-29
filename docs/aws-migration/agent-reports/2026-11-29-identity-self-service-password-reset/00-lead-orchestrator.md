# Self-service password reset for Munaxa sign-in

Date: 29 Nov 2026. Thread: "Enable self-service password reset". Requested by Tamer (owner):
"The reset password should be automated ... the user who forgot his password should reset it by
him self."

Labels: **[V]** verified, **[E]** estimated, **[R]** recommended, **[U]** unverified, **[O]** owner action.

## Result

**Repository work done; nothing applied, deployed or changed in AWS, SES or DNS.** [V]

| Piece | Where | State |
| --- | --- | --- |
| Identity sends email through Amazon SES (`IDENTITY_EMAIL_TRANSPORT=ses`) | munaxa-identity#36 | PR open, CI on GitHub |
| "Forgot your password?" link on the Munaxa sign-in page (English and Arabic) | munaxa-identity#36 | same PR |
| SES sending domain `test.munaxa.com` (DKIM), configuration set, workload-boundary permission | munaxa-platform `infra/aws/bootstrap/email.tf` (this PR) | not applied |
| Identity task role (send from one address only) and the Testing settings that switch reset on | munaxa-platform `infra/aws/stack/identity-email.tf` (this PR) | off by default, not applied |

Once live, a person on the Identity sign-in page (Docs, Work, Control operator and School staff all
sign in there) clicks **Forgot your password?**, enters their email, gets a link valid for 30
minutes, chooses a new password, and every device is signed out. No operator is involved. Everything
the reset flow already guaranteed (identity#9: single-use hashed links, no account enumeration, the
link never in logs, atomic completion, "your password was changed" notice) is unchanged.

## What was wrong before [V]

- Identity has had a full reset flow since identity#9 (11 Nov), but **no way to send email** in
  production. Its configuration refuses `IDENTITY_PASSWORD_RESET=enabled` in production without a
  production transport, so `infra/aws/stack/services.tf` fixed it at `disabled`.
- The sign-in page had **no link** to the reset form.
- Amazon SES in eu-central-1 (read-only check 29 Nov 09:30 UTC via the root connector,
  `sesv2:GetAccount`, `ListEmailIdentities`, `ListConfigurationSets`): `ProductionAccessEnabled =
  false` (sandbox: 200 messages a day, verified recipients only), **no email identity, no
  configuration set**. Nothing was written.

## Design

### Identity (munaxa-identity#36)

- `SesEmailTransport`: SES v2 `SendEmail` with `@aws-sdk/client-sesv2` 3.1169.0 (released 13 Nov,
  over two weeks old), signed by the **ECS task role**. No SMTP user, IAM user, access key or secret.
- The sender is configuration only; message metadata cannot change it.
- Every message carries the configuration set. One SES tag (`template`), never an address or id.
- Failures: throttling, SES 5xx, timeouts and network errors are retried (up to 3 attempts in
  `sendEmail`; SDK retries off so they do not multiply). Everything else is permanent and the link
  is revoked at once. Only the SES error **name** is kept, because SES error messages can contain the
  recipient's address.
- Configuration: `PRODUCTION_EMAIL_TRANSPORTS = ['ses']`; new `IDENTITY_EMAIL_FROM_NAME` (printable
  ASCII without quotes, brackets or backslash, so no header injection), `IDENTITY_EMAIL_SES_REGION`
  (required), `IDENTITY_EMAIL_SES_CONFIGURATION_SET` (required in production).
- Sign-in page: the link appears only when recovery is enabled *and* can deliver, so no one is sent
  to a 404 or 503 page.
- Lockfile: additions only (344 lines); no existing entry changed. The `@munaxa/*` packages could not
  be downloaded here (GitHub Packages needs a token), so the lockfile was resolved against a local
  stand-in registry built from the existing lockfile's own entries, and those entries were restored
  byte for byte afterwards (`git diff` shows 0 deleted lines).
- Local results (Platform 2.5.0 built from source): typecheck 5/5 packages, `@identity/config` 87/87
  tests, new unit tests 13/13, prettier clean. Integration suites (PostgreSQL, Valkey) run in CI.

### AWS (this PR)

`bootstrap/email.tf` (root-applied, like every bootstrap change):

- `aws_sesv2_configuration_set.identity["nonprod"]` = `munaxa-nonprod-identity`: **TLS required**
  to the receiving mail server (a reset link is a credential), bounced and complaining addresses
  suppressed, reputation metrics on.
- `aws_sesv2_email_identity.identity["nonprod"]` = `test.munaxa.com`, Easy DKIM RSA 2048. Testing
  sends from its own subdomain so its reputation never touches production's.
- Workload boundary `OwnEmail` (iam.tf): `ses:SendEmail` on that identity and configuration set only.
  Prod gets nothing until a prod domain is added.
- Output `email_dns_records`: the three DKIM CNAME records for Cloudflare.
- Tests: 29/29 bootstrap tests pass (4 new runs, 3 existing assertions updated for the new
  statement).

`stack/identity-email.tf` (normal reviewed apply path), variable `identity_email_config`, null by
default (task definition unchanged, verified by test):

- Set: an Identity task role with `ses:SendEmail` on the identity and configuration set,
  `ses:FromAddress` = the one sender; and `IDENTITY_PASSWORD_RESET=enabled`,
  `IDENTITY_EMAIL_TRANSPORT=ses`, sender, display name `Munaxa`, region, configuration set and
  `IDENTITY_PASSWORD_RESET_URL=https://id.test.munaxa.com/api/auth/password/reset`.
- Refused by validation: another environment's configuration set, a header-breaking display name,
  or use without the hardened Identity (`identity_security_config`).
- Tests: 132/132 stack tests pass (5 new runs).
- Network: Identity tasks already have a public address and 443 egress, so they reach SES without
  NAT or an endpoint. [V] (`modules/service/main.tf`)
- ALB access logs are not configured, so reset links are not written to load-balancer logs. [V]
  (`edge.tf` has no `access_logs`), a prerequisite from the identity#9 runbook.

## Cost [E]

SES: US$0.10 per 1,000 emails; a reset is two emails. Testing volume is a few dozen a month,
effectively US$0.00. No NAT, endpoint or new always-on resource.

## Owner steps, in order (each a yes/no; Claude does the technical work)

1. **[O] Yes to merge** munaxa-identity#36 and this PR once CI is green. Merging changes nothing in
   AWS (apply is always a separate dispatch). The Identity merge produces a new `testing-*` image
   automatically, as for every Identity change since 25 Nov.
2. **[O] Yes to the bootstrap apply** (SES identity, configuration set, `OwnEmail`). As for every
   bootstrap change this is root in CloudShell; Claude prepares a one-paste plan script and checks
   the result.
3. **[O] Add 3 DNS records in Cloudflare** (type CNAME, "DNS only", grey cloud). The exact names and
   values exist only after step 2; Claude will send them as a copy-paste list. SES then verifies the
   domain by itself (usually within an hour).
4. **[O] Yes to the SES production access request** (file 01). Claude sends it with the connector.
   AWS reviews it, usually within a day. Until granted, reset email only reaches verified addresses.
5. **[O] Yes to the Testing pin + apply**: the new Identity image and `identity_email_config` in
   `nonprod.tfvars`. Claude prepares the PR with declared changes and dispatches the apply after the
   yes. Not before 13:30 UTC on a day Testing is in use.
6. Claude tests it end to end on Testing (a reset for a test account) and reports.

Production: the same, with a `prod` entry in `email_domains` (for example `munaxa.com`) and its own
DNS records, when production is deployed.

## Residual risks

- Recovery trusts the mailbox: whoever controls the address can reset the password. MFA, where
  enrolled, is still required at the next sign-in. A lost second factor is still an operator task.
- After a reset the person signs in again from the product they came from (the reset page does not
  carry the product's return address).
- [U] `ses:FromAddress` is evaluated on the address inside `"Munaxa" <no-reply@test.munaxa.com>`
  (per AWS documentation, not yet observed live). Step 6 confirms it; if SES refused, the fix is a
  one-line policy change.
