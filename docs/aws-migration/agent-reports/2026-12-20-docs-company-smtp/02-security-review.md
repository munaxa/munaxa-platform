# Docs "Company email": independent security review

Date: 20 Dec 2026. Reviewer: Claude (independent review thread, read-only on code). Owner approved the build on 20 Dec 2026.

Scope:
- munaxa-docs#212 (branch `claude/project-thread-w518qx`), reviewed at `d145c35`, re-checked at `da97479`.
- munaxa-platform#532 (same branch name): Terraform `docs_company_mail` (off by default), its own secret `<env>/docs-company-mail`, docs-api egress on 587/465, and the owner script mode `docs-testing-secrets.sh company-mail`.

Nothing was deployed, and the reviewer did not merge the code PRs.

## Result

| Severity | Found | Open after re-check |
| -------- | ----- | ------------------- |
| Critical | 0     | 0                   |
| High     | 0     | 0                   |
| Medium   | 0     | 0                   |
| Low      | 3     | 0                   |
| Info     | 5     | 5 (accepted by the builder, no fix needed) |

## Findings

### L-1 (Low): IPv6 spellings got past the SSRF check. **Fixed in `da97479`.**
The host field accepted `:`, and IP literals went straight to `isPublicAddress` (`allow-listed-http.adapter.ts`, shared with webhooks). That function only unwrapped the dotted mapped form `::ffff:1.2.3.4`. **[V]** Running the original function showed it treated all of these as public: `::ffff:7f00:1` (127.0.0.1), `::ffff:a9fe:a9fe` (169.254.169.254), `::ffff:a00:5` (10.0.0.5), `::127.0.0.1`, `64:ff9b::a00:5`, `fec0::1`, `192.0.0.1` and `198.18.0.1`. On a dual-stack Linux socket, the hex mapped form reaches the IPv4 target.

The impact was small: only ports 587 and 465, only the company's Tenant admin, and rate limited. But it defeated the stated control.

Fix: IPv6 is now judged by its 16 bytes. Mapped, compatible, NAT64 (`64:ff9b::/96`, `64:ff9b:1::/48`) and 6to4 (`2002::/16`) addresses are judged as their embedded IPv4. `fec0::/10`, `100::/64`, `2001:db8::/32`, `192.0.0.0/24` and `198.18.0.0/15` are refused. IPv6 literals and anything containing `:` are refused as the host, in both the contract and the transport.

**[V]** Re-ran the new function on 21 inputs. Every private, mapped, NAT64, 6to4-private, site-local, zone-scoped and documentation address returned false. `8.8.8.8`, `::ffff:8.8.8.8`, `2002:808:808::1` and `2606:4700::1111` returned true.

### L-2 (Low): the fallback sender's display name was not quoted. **Fixed in `da97479`.**
`ResendMailAdapter` built `from` as `${name} <address>`. A real name with a comma ("Acme, Inc") broke the From line, so the fallback mail was refused. A name like `security@bank.com` could also show as an address on Munaxa's verified sending domain.

Fix: `fromHeader()` always quotes and escapes the name and drops line breaks. `senderName` refuses `@`.

### L-3 (Low): the mailbox came from unverified sign-in claims. **Fixed in `da97479`.**
`accountFromIdToken` took `email`, then `preferred_username`. With Microsoft's `common` endpoint, `email` is not verified, and Google's `email_verified` was not checked. The value became the connected account, the audit record, the Graph `from` and the Gmail From.

Fix: Microsoft now uses `preferred_username` only. Google's `email` is used only when `email_verified === true`. Graph `sendMail` no longer sets `from`, so it always sends as the signed-in mailbox.

### Info (accepted as is)
- I-1: `save()` drops a refresh token that the provider rotated during the verify step. Only reliability is affected: the old token keeps working.
- I-2: completing a Microsoft or Google sign-in on a row that is already switched on moves live mail to the new mailbox without a separate Save.
- I-3: the sign-in return page shows `error_description` from the URL. React escapes it, so it is text only. Fixed wording per known error code would be better.
- I-4: if another admin opens a sign-in return link, it uses up that sign-in (state taken before the started-by check). This only lets someone block a sign-in, nothing more.
- I-5: the security group allows 587/465 to `0.0.0.0/0`, so the application check (L-1) is the only barrier to private ranges on those ports.

## Checked and found sound
- **Secrets at rest:** the password and refresh token are write-only (never returned; the view says only "saved" and when). They are sealed with AES-256-GCM under `MAIL_SETTINGS_SEALING_KEY` (its own key, and production requires it to be distinct), with the tenant id as associated data. Without the key nothing is stored.
- **Reuse of the saved password:** it is used only for the same SMTP host, port and username (host lowercased). Changing any of them requires typing the password again, so "Send test email" cannot send the saved password to another server.
- **OAuth:** PKCE S256 (48-byte verifier, sealed). The 32-byte state is stored hashed, used once, expires after 10 minutes, and is bound to the tenant and to the admin who started it. Provider endpoints are fixed in code, the redirect URI is fixed, the send scope is checked, and fetch uses `redirect: 'error'` with a timeout.
- **SSRF and DNS rebinding:** every resolved address must be public. The socket connects to the checked address, while the name stays in SNI and the certificate check. `rejectUnauthorized` is always on, STARTTLS is required on 587, and ports are limited to 587/465 in the contract, the database CHECK, the transport and the Terraform validation.
- **Header injection:** the sender name blocks CR/LF, `<>"\\` and `@`. Non-ASCII is RFC 2047 encoded (`mime.ts`), reply-to is a strict address pattern, and SMTP AUTH values are base64 encoded.
- **Tenant isolation and access:** row-level security comes from the post-migrate `tenant_id` rule, and every repository query is filtered by the context tenant. Delivery runs per tenant (`deliverTenant` sets the context). Only `settings:manage` (Tenant admin) can view or change the settings; API keys cannot hold that permission. There is a per-company rate limit of 10 a minute on save, test and sign-in.
- **Logs and responses:** the logger redacts `password`, `token` and `secret`. Failure reasons are the first line, with the secret removed, capped at 300 characters. The audit records "password replaced" and never the value.
- **Owner script:** the `company-mail` mode writes only its own secret, guarded by the Purpose tag. It takes the Microsoft value as hidden input with format checks, prints no value, keeps an existing sealing key, and reads the value back to verify.
- **Terraform:** off by default. Only secret metadata is read. The client ID is a validated GUID, and the egress ports are validated to 465/587.

## Owner items
None from this review. Turning the feature on in AWS still follows the build report [01-build.md](01-build.md): the owner runs the script, then approves.
