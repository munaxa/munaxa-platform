# Independent security review: Docs signs in with Munaxa (no organisation box)

Date: 1 Dec 2026. Reviewer: independent Claude thread "Review Docs sign-in with Munaxa security" (read-only; no code changed, nothing deployed, no AWS call made).

Requested by the coordinator for the thread "Let Docs sign in with Munaxa" after the owner's message (1 Dec 11:16 UTC): "Work and docs asks for organization, one is optional the second is mandatory".

## Scope (heads reviewed)

| PR | Head | What it does |
|---|---|---|
| munaxa-identity#57 | `582b3a6` | Sign-in page never shows an organisation box; `IDENTITY_OIDC_CLIENT_SECRETS_EXTRA` joined to `IDENTITY_OIDC_CLIENT_SECRETS` |
| munaxa-docs#198 | `e91d9d3` | `MUNAXA_SIGN_IN_ISSUER/TENANTS/CLIENT_SECRETS`; one-click `GET /auth/federation`; `GET /auth/federation/options`; provider row auto-created or repointed (`ensureMunaxa`); callback returns tenant slug |
| munaxa-platform#274 | `9055621` | `docs_munaxa_sign_in` variable; operator-created secret `<env>/identity-oidc-client-docs` (key `CLIENT_SECRETS`) injected into Identity (`IDENTITY_OIDC_CLIENT_SECRETS_EXTRA`) and docs-api (`MUNAXA_SIGN_IN_CLIENT_SECRETS`); docs-provision excluded |

Focus asked: tenant binding of the configured client; login CSRF/state with no tenant named; the auto-created provider row; whether dropping the organisation box can route a sign-in to the wrong organisation.

## Verdict

**No Critical, High or Medium findings. 3 Low (all fixed and verified, see 01-FIX-VERIFICATION.md), 5 Info.** The three PRs may merge after CI under the standing merge rule. L-1 is a one-line Terraform validation and is best added to platform#274 before the Testing switch; L-2 and L-3 can follow.

## What holds (checked in code)

1. **Wrong organisation cannot be chosen by dropping the box (Identity).** For a client bound to one organisation, `/api/auth/oidc/authorize` resolves the organisation from the client (`organisationFor`), and the login page carries it hidden with `organisation_fixed`. If the session belongs to another organisation the person gets the switcher (only if they are an active member) or `access_denied`. For Work (no OIDC, no default organisation), a sign-in naming none goes to `signInWithoutOrganisation`: the address finds its own credential, then only the person's own active memberships are offered. Nothing typed by the person, and no cookie, chooses the organisation any more (`__Host-mx_org` is still written but no longer read for the page).
2. **Tenant is server-side state, not client input (Docs).** `complete()` takes the tenant from the pending authorisation stored under the state digest; the `tenant` field the web posts is ignored by the service. The callback answer's `tenant` is the slug of that stored tenant, which the web then keeps for refresh and sign-out.
3. **Login CSRF / state with no tenant.** The web binds the flow to the browser with an httpOnly, SameSite=Lax cookie holding the SHA-256 of `state`; the callback compares it before calling the API and spends it either way. The API state is single use (deleted on first read), 600 s TTL, nonce stored only as a digest and compared in constant time. Unchanged by #198, and still applied to the no-tenant path.
4. **Token checks.** `iss` must equal `MUNAXA_SIGN_IN_ISSUER`, `aud` the configured client id, signature against Identity's JWKS, nonce bound to this flow. An address finds an account only with `email_verified: true`, and only an account not already bound to a subject. Administrators still need `acr: mfa`. JIT is off unless the tenant's own row says otherwise.
5. **Configuration is strict.** Docs refuses at startup a malformed entry, a client without a secret, one client for two tenants, a tenant without an issuer and a non-https issuer in production; no message quotes a secret. Identity refuses a client listed in both secret lists and keeps every existing secret check on the joined list.
6. **Secret custody.** The secret is never stored in the Docs database: `ensureMunaxa` writes `clientSecret: ''` and clears a secret an administrator once typed. In AWS the Docs client secret is its own operator-created secret, pinned by version, read only by the Identity and docs-api execution roles; docs-api never references School's `identity-oidc-clients`; docs-provision gets neither `MUNAXA_SIGN_IN_*` nor the secret (mocked-plan tests assert all of this).
7. **Plan and cancellation.** A configured tenant ignores the `feature.federation` setting and `sso.federation` plan feature (it is the product's own sign-in) but a cancelled tenant is still refused at offer and again at callback (`entitlements.decide(READ)`).
8. **Break-glass.** A configured tenant counts as federated, so `PASSWORD_SIGN_IN` decides; Testing wiring sets `disabled`, `emergency` remains a switch.

## Findings

### L-1 (Low) Docs does not check which Identity organisation the token is for; the platform does not stop a `*` Docs client

Docs binds a tenant to an Identity client id and trusts `iss` + `aud`. It does not compare the id token's `org` (or `tid`) with an expected organisation. The binding therefore rests entirely on the Docs client being bound to exactly one organisation in Identity. If the Docs client were configured with organisation `*` (as School's deployment client is), any member of any organisation granted to that client could complete a Docs sign-in: with JIT off only an existing Docs user with the same verified address is matched (under ADR-0010 that is the same person), but with the tenant's JIT on, members of other organisations would be provisioned into this Docs tenant.

platform#274's validation checks the client exists and has the Docs redirect URI, but not that its `organisation` is a single key. School, by contrast, checks the `org` claim.

Fix (either is enough, both is best): in platform#274 add `c.organisation != "*"` to the `docs_munaxa_sign_in` validation; in Docs, optionally carry the expected organisation in `MUNAXA_SIGN_IN_TENANTS` (`slug=client-id@org`) and refuse a token whose `org` differs.

### L-2 (Low) Repointing the tenant's provider row keeps old subject links and is not audited

`ensureMunaxa` repoints an existing row (another issuer, or a deleted row) to Identity in place and keeps its id. Users already linked to that row keep the old provider's `externalId`. Consequences: those users cannot sign in through Munaxa (the subject differs and email matching only takes accounts with no `externalId`), and subjects from two issuers share one row. The repoint and the undelete of an administrator-deleted row also write no audit record, although they change the tenant's sign-in configuration.

Testing today has no tenant with another provider, so this is latent. Fix: when the issuer changes, unlink users bound to the row (set `externalId`/`identityProviderId` to null) in the same transaction, and write an audit event (`identity-provider.repointed`) for create/repoint/undelete.

### L-3 (Low, pre-existing, now zero-input) Federation start and callback have no rate limit

`GET /auth/federation` is public and now needs no parameters; each call writes a 600 s pending-authorisation entry to the Docs Redis sidecar and may trigger a discovery fetch. `POST /auth/federation/callback` is also not in `ROUTE_RULES`. Not exploitable for access (state is random, single use and browser-bound), but cheap memory pressure on the sidecar. Fix: add an `auth.federation` rule (per IP) for both routes.

### Info

- I-1 Identity: `__Host-mx_org` is still written after sign-in but no longer read for the page; harmless, can be removed later.
- I-2 Identity (pre-existing): on a deployment with a default organisation the page never carries a product-named organisation; authorize then switches or refuses. Testing has no default.
- I-3 Docs: the tenant's own row still supplies JIT, role mappings and default roles for Munaxa sign-in. This is intended (tenant choice); with JIT on every member of the bound Identity organisation enters Docs.
- I-4 Docs web: `storeSession(result, result.tenant ?? binding.tenant)` keeps `''` if the registry ever returned no slug; refresh would then fail closed.
- I-5 Rotation: Identity and docs-api must be re-pinned to the new secret version in the same apply (documented in platform#274 `data.tf`).

## Rollout checks for the Testing switch (owner yes needed separately)

1. Docs client in `identity_oidc_clients` bound to `munaxa-group`, not `*` (L-1).
2. `<env>/identity-oidc-client-docs` written inside AWS (value never in chat), version pinned in `secret_version_ids` for both services.
3. Identity image with #57 and Docs API/web images with #198 pinned in the same apply.
4. Docs administrators have Identity MFA, since `acr: mfa` is required for them.

## CI at review time

identity#57 and platform#274 checks were still running; docs#198 had isolation and end-to-end checks green, integration and images still running. The authoring thread merges only on green.
