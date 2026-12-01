# Independent security review: simpler Munaxa sign-in (identity#53, school#45)

Date: 1 Dec 2026. Read-only review, nothing pushed to either branch, nothing deployed, AWS untouched.

| PR | Head reviewed | Branch |
|----|---------------|--------|
| munaxa/munaxa-identity#53 | `42b5edc` | `claude/project-thread-fkn3cq` |
| munaxa/munaxa-school#45 | `704e046` | `claude/project-thread-fkn3cq` |

CI on both heads was still running when this review was written; the verdict below is on the code, not on CI.

## Verdict

**0 Critical, 0 High, 0 Medium, 4 Low.** No finding blocks merge. The authoring thread may merge once CI is green.

## Scope

1. Identity: a multi-organisation OIDC client (organisation `*`) may omit `organization`. Identity then uses the session's own organisation if the client serves it, the switcher if the person belongs to a served one, and `access_denied` otherwise (`oidc-provider.service.ts` `organisationOfSession`).
2. School: start without a school code. The deployment client sends no `organization`; the callback accepts any well-formed `org` in the id token and maps it to the ACTIVE `Tenant.identityOrganisation` served by the deployment client (`identity-sign-in.service.ts` `schoolOf`, `verifyIdToken` `ANY_ORGANISATION`).
3. Identity pages take product colours from `?product=` or the `client_id` inside `returnTo`.

## 1. Identity: organisation chosen from the session

What was checked, and why it holds:

- **No cross-organisation code.** In the no-organisation path the served organisation comes only from the signed-in person's own memberships (`identity_person_memberships`, which returns only active tenants), filtered to `status = 'active'`, then intersected with this client's grants (`identity_oidc_client_organisation`, read now). The `current` result requires the membership's tenant to equal `principal.tenantId`, and the existing `tenantId !== principal.tenantId` check still runs after it. The code record stores `principal.tenantId` and `served.key` (the same tenant's key, lowercased). A code can only be issued for the organisation the session is in, and only if the client serves it.
- **Inactive organisations and accounts.** Inactive tenants never appear in memberships; disabled membership accounts are filtered out; the existing `account.status !== 'active'` check still runs.
- **Organisation confusion.** A person signed in to an unserved organisation who belongs to a served one is sent to the switcher (an origin-checked POST and a click, review R-5), never moved silently. Under `prompt=none` they get `login_required`. A person in no served organisation gets `access_denied` with an `ORGANISATION_MISMATCH` audit entry, the same answer as a single-organisation client.
- **Disclosure.** Only the signed-in person's own memberships are read; the client learns nothing about anyone else.
- **Session fixation.** The PR does not change how sessions are created or switched. Sign-in without an organisation uses the existing `signInWithoutOrganisation` path (credential home, then the chooser for several memberships); the login redirect simply omits `organisation=`. An empty `organization=` is still refused (`unknown organization`).
- **Step-up.** The MFA and re-authentication redirects use the organisation resolved from the session, as before.

## 2. School: no-code start

- **Token substitution.** The id token is still fetched server-side with the client secret and PKCE verifier, and checked for signature, issuer, `aud` (the deployment client), nonce (bound to the browser's pending cookie), and verified email. An attacker's code redeemed in a victim's browser fails the nonce check. A token for another client fails `aud` (covered by the new test).
- **Tenant mix-ups.** `org` must match `ORGANISATION_KEY`; `schoolOf` finds the tenant by the unique `identityOrganisation`, requires `status = 'ACTIVE'`, and requires that `clientFor` gives the **deployment** client with the same organisation. Suspended schools, unknown organisations and schools with their own client are refused (`NO_SCHOOL`; all three in the new test).
- **Pending cookie tampering.** The pending cookie is not signed, but it only lives in the person's own browser. Setting `school` to empty lets them reach only the organisation Identity actually signed them in to; setting another school binds the request to that school's organisation and the token must carry it. Neither gives more access.
- **MFA retry.** When School needs a second factor, it restarts with `completed.school` (the resolved slug). That path names the organisation explicitly, so the second round is bound to the same school.
- **School accounts.** `signInWithIdentity` still looks the person up inside the resolved school only; nothing about the account match changed.

## 3. Product colours on Identity pages

Cosmetic only, confirmed:

- `product` is always one of the fixed values `work | school | docs` (`productOf`). From `returnTo` it is read only when `returnTo` starts with `/api/auth/oidc/authorize?`, parsed with `URL`, and reduced to `client_id`'s first word through the same allow-list. It never reaches a URL other than as one of those three literals, and never decides the redirect, the organisation or who may sign in.
- `data-product` and the lockup images are chosen from constants; the lockups are generated `data:image/png;base64` strings.
- CSP unchanged in shape: `style-src` is still one SHA-256 hash of the single `STYLES` string (all palettes sit in it, chosen by `:root[data-product=...]`); `img-src data:` covers the lockups; no script.
- `returnTo` validation is unchanged. The new `/api/auth/signed-in` page is a fixed path with no parameters other than `lang` (`ar` or English).

## Findings

### L-1 (Identity) A deployment with a default organisation signs a no-organisation School request in to that default
`auth.service.ts:218` uses `IDENTITY_DEFAULT_ORGANISATION` when no organisation is posted, and `sign-in.page.ts:173` hides the organisation field when a default exists. With a default set, a `*`-client request without `organization` would sign the person in to the default organisation, not their own home: a person who belongs only to a school gets "invalid credentials", and a member of both gets the switcher. Fails closed, no access gained. Testing is unaffected (`identity_default_organisation = ""`). Suggested fix: for a product OIDC `returnTo` with no organisation, always use `signInWithoutOrganisation`, or document that `*` clients need an empty default.

### L-2 (Identity) Several served organisations: the session's one is used silently
`oidc-provider.service.ts:456`. A person in two schools, signed in to school A, gets A with no question; signed in to an unserved organisation, they land on the switcher, which lists all their organisations, including unserved ones (picking one of those loops back to the switcher). Never grants an organisation they do not belong to; it is a usability and clarity issue. Suggested: School shows which school is open and links to Identity's switcher; optionally the switcher could show only served organisations when it is reached from an OIDC request.

### L-3 (School) Deployment client plus per-school clients: no-code start always uses the deployment client
`identity-sign-in.service.ts:353`. When both exist, `schoolCodeOptional` is true and the code field is hidden, but people at a school with its own client end at "There is no School account for this person" (`NO_SCHOOL`). Fails closed. The page offers "Have a school code? Use it instead", so the way out exists; the message could say so for `NO_SCHOOL`.

### L-4 (Identity) `/api/auth/signed-in` says "You are signed in" without checking a session
`auth.controller.ts:274`. Harmless text and a link to the switcher (which handles no session), but it can be shown to a person who is not signed in. Optional: read the session and show the sign-in link when there is none.

## Not reviewed

- Lint/visual changes to the School admin login page beyond how it starts the sign-in (it calls the fixed path `/api/v1/auth/identity/start`).
- The DSSL exception renewal files carried on both branches (reviewed in `2026-12-01-openssl-exception-renewal/`).
- Docs still has an Arabic transliteration of Munaxa (`ar.ts`, `default-templates.ts`); outside these PRs, already raised with the coordinator by the authoring thread.
