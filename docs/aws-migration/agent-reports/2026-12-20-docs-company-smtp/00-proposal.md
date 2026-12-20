# Docs: let a company send notification emails from its own email server (proposal)

Date: 20 Dec 2026. Asked by Tamer (owner) in the project thread "Let Docs companies send email from their own server".
Status: **proposal only, no code changed.** Owner rule (2 Dec): a new feature is proposed first and built only after Tamer says yes.

## 1. What Tamer asked

> In docs can we add an option to the company settings that the admin add smtp and email sender to send the notifications from it to the user?

And, 20 Dec 22:40 Amman:

> Keep in mind that microsoft need mfa to send from email it will stop using legacy

## 2. How Docs sends email today (checked in munaxa-docs main `48834b2`)

- Every Docs email (approval requests, reminders, digests, and so on) goes through one place: the notification module's `DeliveryService`, which calls one mail adapter for the whole deployment (`NOTIFICATION_PORT`, chosen at start-up in `apps/api/src/infrastructure/infrastructure.module.ts`, `mailAdapterFor`).
- In Testing that adapter is **Resend**, sending from `docs@mail.munaxa.com` (platform#530, `MAIL_DRIVER=RESEND`, `infra/aws/stack/docs.tf`).
- Docs **already has a finished SMTP client** (`apps/api/src/infrastructure/providers/smtp/`): STARTTLS and direct TLS, refuses to send a password without encryption, refuses when a server stops offering STARTTLS (stripping attack), AUTH PLAIN and AUTH LOGIN, tested against recorded server conversations. Today it can only be set for the whole deployment (on-premise), not per company.
- Docs already has a safe way to call addresses a company chooses (`AllowListedHttpAdapter` for webhooks): it checks every DNS answer, blocks private, loopback, link-local (`169.254.169.254`, the AWS metadata address) and carrier NAT ranges, and connects to the address it checked (no DNS rebinding).
- Docs already seals secrets in the database with AES-256-GCM and a versioned key (`prisma-mfa.repository.ts`, ADR-0020). The same pattern fits an SMTP password.
- Company settings live at **Admin > Settings**, behind `settings:manage`, which only the company's Tenant admin role holds.
- **AWS network:** the Docs API task may only connect out on port 443 (`infra/aws/modules/service/main.tf`). SMTP needs ports 587 and 465 opened outward. Microsoft 365 through Microsoft Graph uses 443, so it needs no network change.

## 3. Microsoft 365 and the end of password sign-in (Tamer's point, checked)

Microsoft is switching off password ("Basic") sign-in for sending mail through Exchange Online SMTP:

- **End of December 2026:** off by default for existing Microsoft 365 companies (their admin can still turn it back on for now); unavailable for new ones.
- **From the end of January 2027:** blocked gradually. A company can ask for an exemption for up to 50 mailboxes until 31 March 2027.
- **Final removal date:** Microsoft says it will announce it in the second half of 2027.

Sources: [Microsoft, updated timeline (Jan 2026)](https://techcommunity.microsoft.com/blog/Exchange/updated-exchange-online-smtp-auth-basic-authentication-deprecation-timeline/4489835), [Microsoft, reminder: disabled by default soon](https://techcommunity.microsoft.com/blog/exchange/reminder-smtp-auth-basic-authentication-will-be-disabled-by-default-soon/4583078).

So a plain username and password form is **not enough for Microsoft 365 customers**. Docs needs a "Sign in with Microsoft" option. Google Workspace and Gmail still accept SMTP with an **app password** (needs 2-step on), and most hosting and company mail servers (cPanel, Zoho, Exchange on-premise, Postfix) accept username and password, so SMTP stays the general option.

## 4. Proposed design

### 4.1 Settings screen: Admin > Settings > Company email

Mockups (English and Arabic, "Munaxa" kept in Latin letters):

| | English | Arabic |
| --- | --- | --- |
| Mail server (SMTP) | ![](mockups/smtp-en.png) | ![](mockups/smtp-ar.png) |
| Microsoft 365 | ![](mockups/ms-en.png) | ![](mockups/ms-ar.png) |

1. **Send notification emails from:** `Munaxa` (default, today's behaviour, `docs@mail.munaxa.com`) or `Our own email server`.
2. **How Docs signs in to your server**, two tabs:
   - **Mail server (SMTP):** server, port, security (STARTTLS on 587 or TLS on 465; no "none"), username, password.
   - **Microsoft 365:** a "Sign in with Microsoft" button. The company signs in once with the mailbox that sends (for example `notifications@theircompany.com`) and approves "send mail as this user". Docs then sends through Microsoft Graph. **No password is stored**, it works with MFA, and it keeps working after Microsoft's 2027 cut-off. Shows "Connected as ..." and Disconnect.
3. **Sender name, sender email address, reply-to (optional).**
4. **"If your server fails, send from Munaxa instead"** (on by default).
5. **Send a test email** to any address the admin types (defaults to their own). Shows the server's own answer if it fails, for example "535 Authentication failed".
6. A status line: emails sent and failed from their server in the last 24 hours, and a warning when Munaxa had to step in.
7. A side box with SPF, DKIM and DMARC help.

Saving runs the test first: settings that cannot send are not saved as active.

### 4.2 Who can change it

Only the company's **Tenant admin** (`settings:manage`). Every change (server, sender, switch on or off, password replaced, Microsoft connected or disconnected) is written to the Docs audit trail with who did it, never with the password. Munaxa staff (Control) cannot read the password either.

### 4.3 How the password and the Microsoft sign-in are kept safe

- Sealed with AES-256-GCM under a **new, separate key** `MAIL_SETTINGS_SEALING_KEY` (one key, one purpose, rotatable, like `MFA_TOTP_SEALING_KEY`), stored in AWS Secrets Manager. The company id is bound into the seal, so a sealed value copied to another company does not open.
- **Never shown again.** The API never returns it; the screen only shows "Saved on (date)" and a Replace button. Leaving the field empty keeps the old one.
- Never written to logs, error messages, the audit trail or the test-email result.
- Microsoft: Docs stores only the sealed refresh token Microsoft gives, never a password. Disconnect deletes it. If the company's Microsoft admin revokes access, Docs falls back to Munaxa and warns.

### 4.4 Falling back to Munaxa

- If the company server refuses the sign-in, cannot be reached, or times out, the email goes out from `docs@mail.munaxa.com` with the company's sender name and reply-to address, so people still get it.
- If the server rejects **one recipient** permanently (5xx for that address), that is not a server failure: it is recorded as a bounce like today.
- After 3 failures in a row, Docs stops trying the company server for 15 minutes (so each email is not delayed by a timeout), shows a red warning on the settings page and emails the Tenant admins once.
- If the admin turned fallback off, emails wait and retry like today, and the warning still shows.

### 4.5 SPF and DKIM notes for the customer (shown on the page and in the help)

- Mail goes out **from their own server**, so SPF, DKIM and DMARC are theirs and work as for their other mail. They should check: SPF lists the server, DKIM signing is on, and a DMARC record exists. Microsoft 365 and Google Workspace do this for their own domains when set up.
- The sender address must be one their server is allowed to send as (Microsoft 365: the signed-in mailbox, or one it has "Send As" rights on).
- Fallback mail comes from `docs@mail.munaxa.com`, so it passes Munaxa's own SPF and DKIM. Docs never sends **their** address through Munaxa's servers, which would fail DMARC and land in spam.

### 4.6 Security risks and how the design handles them

| Risk | What could happen | Control |
| --- | --- | --- |
| SSRF to internal addresses | An admin types `10.0.x.x`, `localhost`, `169.254.169.254` or a name that points there, and uses Docs to probe or reach Munaxa's private network. | Same check as webhooks: resolve the name, refuse if **any** answer is private, loopback, link-local, carrier NAT, multicast or IPv6 local; connect to the checked address only (no rebinding). Error says "not allowed" without the resolved address. |
| Ports | Port scanning, or talking SMTP to another service. | Only 587 (STARTTLS) and 465 (TLS). No port 25, no other port. Rate limit on "Send test email" (5 a minute per company). |
| TLS | Password sent in clear, or to a fake server. | Encryption always required, certificate always checked (no "accept any certificate" option in the cloud), STARTTLS stripping refused (already built). |
| Password leak | Seen on screen, in logs, in API answers, in a backup. | Sealed with its own key, write-only in the API, never logged, bound to the company. |
| Abuse of the test button | Used to send spam through the company's server. | Only Tenant admin; fixed test text; one recipient; rate limit; audit row. |
| Header injection | A sender name with line breaks adds hidden headers. | Sender name and addresses validated, no line breaks; MIME builder already encodes headers. |
| Wrong company's server | Company A's email goes through company B's settings. | Settings are looked up by the company of each message, tested so. |
| Microsoft token misuse | A stolen token sends as the customer. | Token sealed like the password; only the "send mail" permission; disconnect deletes it; the customer can revoke in Microsoft at any time. |
| Slow server | Every email waits on a timeout. | 15 s timeout and the 15-minute pause after 3 failures. |

## 5. What it costs and what Tamer would need to do

- **AWS:** no new service. One security-group change for Docs (outbound 587 and 465), applied with the next Testing deploy (owner Approve as usual). No extra monthly cost worth counting.
- **Microsoft 365 option, one-time owner step:** Munaxa needs its own free app registration in Microsoft Entra ("Munaxa Docs mail", multi-company, permission `Mail.Send`). Tamer does not use Microsoft 365, so this needs a free Microsoft Entra account (an Azure free account gives one). Claude prepares exact click steps. Until that exists, the Microsoft tab says "coming soon" and the SMTP part still works. Some companies only let their IT admin approve new apps; then their IT admin clicks approve once. Becoming a "verified publisher" at Microsoft (needs the registered company) removes the "unverified" label later.
- **Build size:** about one day of work in munaxa-docs (database table, settings API, screen in English and Arabic, per-company mail sender with fallback, Microsoft sign-in), plus platform (security group, new secret), then an independent security review before merge. Not deployed until Tamer asks.

## 6. Options for Tamer

1. **Build both: SMTP and Sign in with Microsoft (recommended).** Works for every mail server, and for Microsoft 365 after 2027.
2. **SMTP only now, Microsoft later.** Smaller build, but most Microsoft 365 companies will stop working from early 2027 unless they get Microsoft's temporary exemption.
3. **Not now.** Docs keeps sending from `docs@mail.munaxa.com` for everyone.
