# Docs signs in with Munaxa, no organisation to type (1 Dec 2026)

Owner, 1 Dec 2026 11:16 UTC: "Work and docs asks for organization, one is optional the second is
mandatory." Docs in Testing used its own password page and needed the organisation slug
(`munaxa-internal`); Work's sign-in page (Identity) showed "Organisation (optional)".

## Result

| Change | PR | State |
| --- | --- | --- |
| Identity sign-in page never shows an organisation box (people in several organisations pick one after the password, ADR-0010); `IDENTITY_OIDC_CLIENT_SECRETS_EXTRA` so the Docs client secret has its own secret | munaxa-identity#57 | open, review requested |
| Docs: Munaxa sign-in as deployment configuration (`MUNAXA_SIGN_IN_*`), one *Sign in with Munaxa* button with nothing to type, secret never stored in the database, emergency administrator password kept | munaxa-docs#198 | open, review requested |
| Platform: `docs_munaxa_sign_in` variable, operator-created secret `<env>/identity-oidc-client-docs` (JSON key `CLIENT_SECRETS`) read by Identity and docs-api, provision task left without it | this PR | open |

Nothing deployed. AWS untouched.

## How it works

1. The Docs sign-in page asks the Docs API whether the organisation is needed
   (`GET /api/v1/auth/federation/options`). With one tenant configured for Munaxa sign-in (Testing:
   `munaxa-internal`), it is not: the page shows one button.
2. The button starts the OIDC flow with the deployment's client `docs-munaxa-group` (bound in
   Identity to the `munaxa-group` organisation). No email, no organisation, no `login_hint`.
3. Identity asks for the email and password (and MFA) in Docs colours (client id starts with
   `docs-`, identity#53/#55).
4. Docs checks the id token exactly as before (state, nonce, signature, issuer, audience, checked
   address, administrators' second factor), links the existing Docs user, and keeps the tenant slug
   the API returns for refresh and sign-out.

The client secret is generated inside AWS and stored only in `munaxa-nonprod/identity-oidc-client-docs`;
Identity reads it as `IDENTITY_OIDC_CLIENT_SECRETS_EXTRA`, Docs as `MUNAXA_SIGN_IN_CLIENT_SECRETS`.
School's secret in `identity-oidc-clients` is not read, copied or regenerated.

Break-glass: once a Docs client is configured the platform sets `PASSWORD_SIGN_IN=disabled`;
setting `password_sign_in_emergency = true` makes it `emergency`, which still admits a Docs tenant
administrator with their Docs second factor.

## Tests [V]

- Identity: config 105 pass, sign-in page and QR suites pass, build and typecheck pass.
- Docs: new integration suite (local PostgreSQL 16) 11 pass; all identity integration suites 192;
  API unit 1082; web 541; i18n 80; contracts 63.
- Platform: `tests/docs-munaxa-sign-in.tftest.hcl` 4 pass (both services read one pinned secret,
  docs-api never reads School's secret, provision task has none, the client must exist in
  `identity_oidc_clients` with the Docs callback and start with `docs-`); full stack suite run locally.

## Testing rollout (needs Tamer's yes) [O]

1. Merge identity#57 and docs#198 after the independent review; Testing images publish from main.
2. Write the secret inside AWS (random value, never shown), KMS `alias/munaxa-nonprod-data`.
3. Pin PR: add `docs-munaxa-group` (organisation `munaxa-group`, redirect
   `https://docs.test.munaxa.com/auth/federation/callback`) to `identity_oidc_clients`,
   `docs_munaxa_sign_in = { tenant = "munaxa-internal", client_id = "docs-munaxa-group" }`, the secret
   version, and the new Identity, Docs API and Docs web images. Applied only while Testing is down,
   or with a plan that keeps desired counts and the H-20 schedule.
4. Sign in to Docs with admin.tamer@munaxa.com: one click, Munaxa page in Docs colours, back in Docs.

## Independent security review (platform#275) [V]

No Critical, High or Medium. Three Low, all fixed:

- **L-1** Docs does not read the token's `org`, so the tenant binding rests on the Docs client being
  bound to one organisation. Fixed: `docs_munaxa_sign_in` refuses a client whose organisation is `*`
  (and `identity_oidc_clients` already refuses `*`).
- **L-2** Pointing an existing provider row at Munaxa kept users linked to the old issuer's subjects
  and wrote no audit event. Fixed (docs `2cae7e9`): the links are cut (people link again by their
  checked address) and the change is audited `IDENTITY_PROVIDER_CHANGED`
  (`by: MUNAXA_SIGN_IN_CONFIGURATION`, never the secret). Integration test covers both.
- **L-3** (pre-existing) no rate limit on `GET /auth/federation` and the callback. Fixed: rule
  `auth.federation`, 30 per 5 minutes per IP, refused rather than unlimited when Redis fails.
