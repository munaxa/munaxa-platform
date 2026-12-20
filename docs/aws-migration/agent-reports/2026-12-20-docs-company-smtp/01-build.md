# Docs Company email: build (20 Dec 2026)

Owner decision 20 Dec 2026: build "SMTP and Microsoft sign-in", and "Sign in with Google: build it,
off until Google approves". Proposal: [00-proposal.md](00-proposal.md).

## What was built

| Repository | PR | What |
| --- | --- | --- |
| munaxa-docs | [#212](https://github.com/munaxa/munaxa-docs/pull/212) | Settings > Company email (API + English/Arabic screen), new table `company_mail_server`, delivery through the company's server with fallback to Munaxa |
| munaxa-platform | this PR | `docs_company_mail` Terraform setting (off by default): own secret `<env>/docs-company-mail`, docs-api egress 587/465; owner script mode `docs-testing-secrets.sh company-mail` |

### The screen (Administration > System > Company email, company admin only)

- **Send notification emails from:** Munaxa (default, unchanged) or Our own email server.
- **How:** Mail server (SMTP: server, STARTTLS 587 or TLS 465, username, password), Microsoft 365
  (Sign in with Microsoft), Google (Sign in with Google, shown "Not available yet" until Google
  approves the app).
- Sender name, sender address (SMTP; with Microsoft/Google the signed-in mailbox sends), reply-to,
  "If your server fails, send from Munaxa instead" (on by default).
- **Send a test email**, status warnings (failing, paused, sent from Munaxa instead), SPF/DKIM/DMARC tips.
- Disconnect asks for confirmation first.

### Security controls

- Only `settings:manage` (Tenant admin); rate limited per company; every change audited without the password.
- Password / refresh token sealed with AES-256-GCM (key `MAIL_SETTINGS_SEALING_KEY`, tenant id as
  associated data), never sent back to the browser. A saved password is reused only for the same
  server, port and username, so changing the server cannot send the old password somewhere else.
- SMTP: ports 587/465 only; every DNS answer must be a public address and the connection goes to
  the checked address (no DNS rebinding to internal hosts); certificates always verified.
- Sign-in: OAuth 2 with PKCE; state is single use, 10 minutes, same admin; the send permission must
  actually be granted; provider calls refuse redirects.
- Save first signs in to the server; nothing is stored if that fails.
- 3 server failures in a row: paused 15 minutes, company admins told once, mail falls back to Munaxa.

### Platform

- `docs_company_mail = null` (default): nothing changes. Non-null: docs-api reads
  `MAIL_SETTINGS_SEALING_KEY` (and `MAIL_OAUTH_MICROSOFT_CLIENT_SECRET` when `microsoft_client_id`
  is set) from `<env>/docs-company-mail`, gets `MAIL_OAUTH_MICROSOFT_CLIENT_ID` as plain config,
  and may connect out on 587 and 465. docs-web gets nothing.
- The secret is written only inside AWS by the owner script (`company-mail` mode): it generates the
  sealing key once and keeps it, asks for the Microsoft client secret with hidden input, never reads
  or changes a Docs bundle. Offline tests: 5 new, 28 pass. Terraform mocked tests: 4 new, pass.

## Not done (owner steps, nothing deployed)

Testing stays off. To switch it on later:

1. **Entra app (Microsoft sign-in), in the free Entra you already have**, as a separate app
   registration (not the Identity sign-in one):
   1. portal.azure.com > Microsoft Entra ID > App registrations > New registration.
   2. Name `Munaxa Docs company email`. Supported account types: **Accounts in any organizational
      directory (multitenant)**. Redirect URI: Web, `https://docs.test.munaxa.com/admin/company-email/connected`.
   3. API permissions > Add > Microsoft Graph > Delegated: `Mail.Send`, `offline_access`, `openid`, `email`.
      No admin consent needed on your side.
   4. Certificates & secrets > New client secret (24 months). Copy the **Value** only into the
      owner script prompt, never into a chat.
   5. Send Claude the Application (client) ID (it is public).
2. CloudShell: `/bin/bash -p ./docs-testing-secrets.sh company-mail`, paste the secret Value at the
   hidden prompt, type WRITE, send Claude the `version_id` line.
3. Claude sets `docs_company_mail = { microsoft_client_id = "<id>" }` and the version pin, and the
   next Testing start applies it (Docs API image with #212 + migration).

Google: stays off. Turning it on needs a Google Cloud OAuth client with the `gmail.send` scope and
Google's app verification (sensitive scope); until then the screen shows "Not available yet".

## Security review

[02-security-review.md](02-security-review.md): 0 Critical, 0 High, 0 Medium, 3 Low, 5 Info. All three
Lows fixed in munaxa-docs `da97479` and re-checked:

- L-1: the SSRF address check now judges IPv6 by its bytes (mapped, compatible, NAT64 and 6to4 forms
  are judged as their IPv4), adds the missing reserved ranges, and refuses IPv6 literals as a server name.
- L-2: the Munaxa fallback quotes and escapes the sender name; a sender name cannot contain `@`.
- L-3: the connected mailbox comes only from verified claims (Microsoft `preferred_username`, Google
  `email` with `email_verified`); Microsoft sends as the signed-in mailbox (no `from`), so with Microsoft
  the mailbox's own display name is shown, not the sender name typed on the screen.

Info items accepted for now: I-1 (a token rotated during Save is not kept; the next send refreshes it),
I-2 (signing in again switches live mail to the new mailbox without a Save), I-3 to I-5 as in the review.

munaxa-docs#212 merged as `1f44be8`. Not deployed.
