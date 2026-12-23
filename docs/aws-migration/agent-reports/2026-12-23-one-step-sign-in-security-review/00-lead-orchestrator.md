# Security review: one-step Munaxa sign-in for Docs, and "open the app" after setting a password

Date: 23 Dec 2026. Reviewer: independent Claude thread "Review one-step sign-in security".
Asked for by Tamer in the thread "Improve the Control website" (one Munaxa sign-in: email and
password once, Munaxa finds the company; after setting a password the button opens the app).

Read only. No AWS call, no Testing change, no code pushed to the reviewed PRs.

## What was reviewed

| PR | Commit | State at review | What it does |
| --- | --- | --- | --- |
| [munaxa-docs#219](https://github.com/munaxa/munaxa-docs/pull/219) | `23f94cf` | open, all 12 CI checks green | Docs starts Munaxa sign-in through the cloud client naming no organisation; the callback picks the tenant from the **verified** `org` claim; Munaxa staff fall back once to this Docs' own organisation on `access_denied`. |
| [munaxa-identity#91](https://github.com/munaxa/munaxa-identity/pull/91) | `9d526fa` | open, CI green | "Password changed" and "Joined" pages show "Open Munaxa Docs/Work/School", address taken from the configured OIDC clients. Docs email link no longer carries `?organisation=`. |
| [munaxa-identity#90](https://github.com/munaxa/munaxa-identity/pull/90) | `ee4c012` on main | merged | "You now have Munaxa Work" notice to a person who already has an account when a product is added. |

Focus asked: cross-tenant sign-in (a person ending up in the wrong company), open redirect, and
account or tenant enumeration.

## Verdict

**0 Critical, 0 High, 0 Medium, 1 Low, 5 Info.** (L-1 fixed in `04ef259`, see [01-recheck.md](01-recheck.md): 0 open.) Nothing blocks the merge under the "no open
Critical, High or Medium" rule. L-1 is handed back to the building thread.

## How the tenant is chosen (checked end to end) [V]

1. Docs `GET /auth/federation` with no address and no organisation (and not `internal=1`) builds an
   authorization request with the **cloud client**, no `organization`, no `login_hint`. The pending
   flow is stored with `tenantId: null, discover: true`, keyed by the state digest, holding the
   nonce digest (`federation.service.ts` `offerFor` / `authorizationFor`).
2. Identity (`oidc-provider.service.ts` `authorize`): a multi-organisation client naming none takes
   the session's organisation **only if** the person is an active member of it **and** the cloud
   client is granted to it (`identityOidcClientOrganisation`). Signed in elsewhere, it sends the
   person to the organisation switcher (an origin-checked POST, a click). A member of no served
   organisation gets `access_denied`. The code record carries `served.key`, and the ID token's `org`
   claim is that key.
3. Docs callback (`complete` -> `discovered` -> `verifiedClaims`): state is single use (deleted
   before anything else), the token is verified with the **cloud** client (signature, issuer,
   audience = cloud client id, expiry, nonce against the stored digest) **before** any tenant is
   chosen. Only then is the tenant looked up by the verified `org` (`cloudTenantOf`).
4. Every existing check then runs on that tenant: `munaxaProviderFor(tenant)` must be the cloud
   client (a tenant with its own configured client fails `discover && !cloudClient`), the directory
   must still map the tenant to that organisation (`cloudOrganisationOf(tenant) === org`, strict),
   the token `org` must equal it, and the plan must allow sign-in.
5. Directory: `docs_cloud_tenant.organisation` is `UNIQUE` and constrained to lower case
   (`infra/sql/directory/01-directory.sql`), the API serves only `ACTIVE` rows, and rows whose id or
   slug the catalogue names are dropped. So one organisation maps to at most one served tenant.
6. Account linking inside the tenant is unchanged: email-match only with `email_verified: true`,
   just-in-time accounts off unless the tenant's own record turns them on.

Result: the browser cannot name or influence the tenant; a person can reach only a tenant made for
an organisation they are an active member of and that the cloud client serves. A token from another
client, a token with no `org`, an `org` with no Docs here, and a replayed state are all refused
(covered by the new integration tests, green in CI).

## Findings

### L-1 (Low, docs#219): the `access_denied` fallback runs without checking `state`

`apps/web/src/app/auth/federation/callback/route.ts`: on `?error=access_denied` the route spends the
binding cookie and, if the binding was one-step, starts this Docs' own organisation's sign-in and
redirects to Identity. It never compares the callback's `state` with the binding's `stateDigest`.
The binding cookie is `SameSite=Lax`, so a link on another site
(`https://docs…/auth/federation/callback?error=access_denied`) carries it.

Impact: only while a person has a one-step sign-in in progress (binding cookie within its TTL). The
forged link turns it into the internal-organisation sign-in; with a live Identity session, a Munaxa
staff member is signed in to Munaxa's own Docs as themselves without a click. A customer person is
refused by Identity (not a member) and lands on the normal failure page. No other person's account,
no other tenant, no open redirect (`next` comes from the httpOnly binding through `safeDestination`).
Before this PR a forged error could already cancel a sign-in in progress; the new part is the
automatic restart.

Fix (small): follow the fallback only when `params.get('state')` digests to the binding's
`stateDigest` (the same check `completeFederatedSignIn` does); otherwise spend the binding and go to
the failure page as before. Add a unit test: an error callback with a wrong or missing state does
not start the internal flow.

### I-1 (Info, docs#219): people in several customer organisations

The PR text says Identity "asks them to choose only among their own organisations". In the code,
Identity uses the organisation the person is signed in to if the cloud client serves it; otherwise
it opens the general organisation switcher, which lists all their organisations, including ones
without Docs (choosing one of those brings them back to the switcher). The "Sign in to another
organisation" link on Docs is removed. So a person in two customer organisations goes to the one
they are signed in to, and must switch at Munaxa first to reach the other. Always one of their own
organisations: not a cross-tenant risk, a usability note.

### I-2 (Info, docs#219): Munaxa staff who are also members of a customer organisation

They now land in that customer's Docs automatically (Identity does not answer `access_denied`, so
the internal fallback never runs). `/login/company?organisation=<own>` still names the own
organisation. Expected by design; noted for the owner's testing.

### I-3 (Info, docs#219): a new customer's first sign-in can miss for a few seconds

`cloudTenantOf` shares the 5-second miss throttle and 30-second snapshot with the slug/id lookups.
A customer made a moment ago may get one failure page; retry works. No security effect; fails closed.

### I-4 (Info, identity#91): no open redirect on the done/joined pages

`productHomeFor` takes the product from `signInProductOf` (fixed list) and the address only from
`IDENTITY_OIDC_CLIENTS` (first https redirect URI, origin only, escaped in the page). The request's
`organisation` only chooses among configured clients. Both pages are shown only after a valid reset
or join token, so they are not a probe for which organisations have their own client. The client is
matched to a product by its id prefix (`docs-…`, `work-…`), an operator naming rule worth keeping.

### I-5 (Info, identity#90): notice email and enumeration

`POST /api/auth/oidc/accounts` and `/work-owner` are reachable only by authenticated product clients
allowed to invite, and only for an organisation the client serves. The response bodies are unchanged;
the 429 path now reads the account before answering (previously nothing was read), which changes no
answer. At most one notice per address, organisation and product in the 10-minute window, shared with
the invitation. No token in the mail; fixed wording; link from configuration. No finding.

## What the building thread needs to do

- L-1: add the state check to the error fallback (or accept it as an owner-accepted Low). Reviewer
  will re-check the fix commit and add `01-recheck.md` here.
- Reviewer does not merge the code PRs.
