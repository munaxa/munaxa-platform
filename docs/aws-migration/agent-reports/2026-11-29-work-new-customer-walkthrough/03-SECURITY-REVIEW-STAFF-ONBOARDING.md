# Security review 02: staff onboarding (account creation and invitation acceptance)

Independent, adversarial review. Nothing in the repositories was changed, committed or pushed.
Probes and integration suites ran only against throwaway databases (`identity_review_test`,
`work_review_test`) and Redis db 9, all dropped or flushed afterwards. The walkthrough database
was not touched.

| Repository | PR | Head reviewed | Merge base |
| --- | --- | --- | --- |
| munaxa-identity | #44 | `bb1a8b6` | `ce214ae` |
| munaxa-work | #73 | `5d8a5e9` | `85164a0` |
| munaxa-platform | #242 | `24796fe` | `3285098` |

Diffs were taken as `origin/main...FETCH_HEAD` of `claude/project-thread-9jhzym`.

## Verdict

**Mergeable once the two Medium findings are fixed or accepted as known risk. There are no Critical
or High findings.** The core controls hold:

- the tenant in acceptance comes from the token's organisation
- the email is kept only when `email_verified === true`
- the credential compare runs in constant time
- PKCE S256 is required, redirects match exactly, and the code is single use
- the link host comes from configuration, and email headers and HTML are escaped
- no PII is logged

The weaknesses are about abuse across organisations and about an administrator attaching an
existing account (including their own) to someone else's employment.

## Findings

| ID | Severity | Title |
| --- | --- | --- |
| S2-1 | Medium | Address squatting: any customer admin can block an address from every other organisation |
| S2-2 | Medium | Employee-login attaches an existing account, including the caller's own, to any unlinked employment with no consent |
| S2-3 | Low (hardening, Medium if `work_app` is ever compromised) | `app_bound_tenant_of` / `app_bound_memberships_of`: `search_path` without `pg_temp`, PUBLIC EXECUTE; temp-table shadowing demonstrated |
| S2-4 | Low | Cross-organisation enumeration through `ACCOUNT_UNAVAILABLE` |
| S2-5 | Low | Account created before the role is checked: orphan account, no creation audit |
| S2-6 | Low | Concurrent employee-login conflict leaves an orphan Identity account with a role and a sent invitation |
| S2-7 | Low | Withdraw is not atomic with acceptance; Work's withdraw leaves membership and link in place |
| S2-8 | Low | Resend leaves earlier invitation links valid |
| S2-9 | Low (off by default) | Native sign-in: private-use schemes in production plus silent authorize within the re-authentication window |
| S2-10 | Low (off by default) | Native refresh tokens not bound to a client; revoke unauthenticated |
| S2-11 | Low | `identity_create_customer_organisation` executable by the runtime role `identity_app` |
| S2-12 | Info | `identity_identifier_elsewhere` costs O(number of tenants) per add |
| S2-13 | Info | Directory shows member emails to membership readers without MFA |
| S2-14 | Info | `__Host-mx_org` hint cookie reveals the last organisation on shared computers |

---

### S2-1 Medium: address squatting and denial of service across organisations

**Evidence**

- `munaxa-identity/apps/api/src/organisation/organisation-accounts.service.ts:107-131`: `add()` creates a
  local account with an unusable random password for any syntactically valid address.
- `munaxa-identity/prisma/migrations/20261130120000_identity_account_invitations/migration.sql:35-66`:
  `identity_identifier_elsewhere` counts every account in every other tenant, including unused
  invitation accounts.
- `accountFor` (`organisation-accounts.service.ts:239`) refuses with `ACCOUNT_UNAVAILABLE` when that function returns
  true. The operator's `work-customer-create` (`apps/api/src/ops/customer-operator.ts`) runs the
  same check before it creates the owner.
- Limits:
  - `organisationLimiter` allows 120 requests a minute per user and 600 a minute per tenant (`organisation-roles.service.ts`).
  - `claimSend` allows one email per address per organisation per 10 minutes.
  - There is no daily cap and no cap on the number of accounts.
- `withdraw()` (`:164-185`) removes roles and revokes links but keeps the account, so the address stays taken.

**Exploit**

1. A customer administrator (or anyone holding a stolen admin session) scripts `POST /accounts` for
   a competitor's staff addresses, or for a whole address list. That is about 864k addresses a day per tenant.
2. Each address now "exists elsewhere".
3. When the real employer, or a new customer's owner, is onboarded, Identity answers `ACCOUNT_UNAVAILABLE`.
4. Withdrawing does not free the address.

Each add also sends a Munaxa-branded invitation to the address. The email does not name the
organisation (`delivery/messages.ts`), which makes it useful for spam or phishing that rides on
Munaxa's sender reputation.

**Fix**

- Do not count unused invitation accounts in `identity_identifier_elsewhere`. The simplest rule:
  an address is "elsewhere" only when it has a password set, a verified email, or a federated
  identity.
- Or delete the invitation account on withdraw and when it expires.
- Add a daily per-tenant cap on new invitation accounts, and alert on it.
- Name the inviting organisation in the email.

### S2-2 Medium: an admin attaches an existing account, including their own, to another employment

**Evidence**

- `munaxa-work/apps/api/src/identity/employee-logins.service.ts:84-117`:
  - `add` checks `MANAGE`.
  - `existingLogin` (`:178-200`) only checks whether *this employment* already has a holder.
  - It then calls `identity.addLogin` with `work-employee`.
- On the Identity side, an existing account in the same organisation is reused. `roles.assign`
  returns `changed:false` at `munaxa-identity/apps/api/src/organisation/organisation-roles.service.ts:303`,
  *before* the self-assignment check at `:304`. An admin who already holds `work-employee`
  therefore passes for their own account.
- `munaxa-work/packages/modules/identity/src/application/employee-login.use-case.ts:93-105`:
  - reuses the active membership
  - links the employment directly, with no acceptance by the person
  - makes it primary when the member has no primary link (`:155-161`)
- Own-record reads (payslips, leave) resolve through the primary employment link
  (`PayrollAudiencePort.ownEmployment`).

**Exploit**

1. An HR admin with `identity.membership.manage`, but without payroll read, holds `work-employee`
   with no primary link, or has no employment link at all.
2. They call `POST /identity/employee-logins` with their own email and the CFO's employment, which
   has no login yet.
3. They now see the CFO's own payslips and leave through the employee portal.

The same works with any colleague's existing account. The colleague gets a second employment that
was never theirs, and no confirmation step stops it.

This largely re-exposes a capability that already exists through `employment-link.manage`
(`employment-linking.use-case.ts`, which can also step down the current primary). This PR adds a
second, friendlier route to it under a different permission.

**Fix**

- Refuse when `platformUserId` resolves to the calling principal. Check this in the use case,
  not only in Identity.
- Move the self-assignment check in `assign` above the `changed:false` early return.
- When the account already exists and is in use, create a pending link that the person must accept
  instead of linking at once. Never make it primary when another link exists.
- Audit the link with the actor.

### S2-3 Low (hardening): `search_path` without `pg_temp` on the bound-tenant functions

**Evidence**

`munaxa-work/prisma/migrations/20261130120000_bound_tenant_of/migration.sql:10-42`:

- `app_bound_tenant_of` is `security definer` with `set search_path = public`. Because `pg_temp`
  is not named, it is searched *first*.
- The function has no `revoke ... from public`.

On the throwaway DB, `pg_proc` showed:

- owner `work_membership_resolver`
- `proconfig {search_path=public}`
- `has_function_privilege('public', ..., 'execute') = true`
- `work_app` holds `TEMP` on the database

`app_bound_memberships_of` (ADR-0077) has the same pattern.

**Proof** (as `work_app` on `work_review_test`):

```
select app_bound_tenant_of('https://issuer.example','org-x');        -> null
create temp table tenant_platform_binding (...); insert ...; grant select ... to public;
select app_bound_tenant_of('https://issuer.example','org-x');        -> 11111111-1111-4111-8111-111111111111
```

**Impact**

Anyone who can run SQL as `work_app` (or as any role, given PUBLIC EXECUTE) can make the
resolver answer any tenant they choose. That subverts the binding the acceptance route trusts.
It needs SQL access, so it is not reachable over HTTP today. That is why it is rated Low.

**Fix**

- Use `set search_path = public, pg_temp`, or `pg_catalog, public, pg_temp`, with `pg_temp` last.
- Schema-qualify `public.tenant_platform_binding`.
- `revoke execute ... from public; grant execute ... to work_app;`.
- Apply all of this to `app_bound_memberships_of` too.

### S2-4 Low: enumeration across organisations

`ACCOUNT_UNAVAILABLE` (409) against `201 invited` tells a customer admin whether an address has a
Munaxa account in another organisation, or is on a domain owned by another organisation's SSO.
The answer is identical for both reasons, as designed, but it still leaks whether an address is
known to Munaxa at all. Rate limits (S2-1) bound the speed but not the total.

**Fix:** accept the residual risk explicitly, or add a daily per-tenant cap, together with S2-1.

### S2-5 Low: the account is created before the role is refused

`organisation-accounts.service.ts:122-131`: `accountFor` creates the account, then `roles.assign`
runs at `:126`. If the role is refused, the method returns before `record('account.created')` at `:131`.

The result:

- an unaudited orphan account that still counts for S2-1
- a retry that reports `created:false`

**Fix:** check that the role is assignable before `accountFor`, or audit at creation time.

### S2-6 Low: orphan account after a concurrent conflict

`employee-logins.service.ts:89-104`:

1. `existingLogin` runs and finds no holder.
2. Then `identity.addLogin` creates the account, gives the role and sends the email.
3. Then the command runs. If another admin linked the employment in between, the command refuses
   (`EMPLOYMENT_HAS_ANOTHER_LOGIN`, or a unique violation).

The Identity account, its role and its live invitation link stay behind.

**Fix:** on refusal, call `withdrawInvitation` for an account created by this request. Or reserve the
employment in Work before calling Identity.

### S2-7 Low: withdraw races with acceptance and is incomplete in Work

`organisation-accounts.service.ts:164-185`:

- `unusedInvitation` is checked once, then roles are removed one by one, then links are revoked.
- There is no lock or transaction.

The race: the person accepts between the check and `roles.remove`. They end up with an active
account and some or all roles removed. The race window is small and the outcome is failure in
the safe direction, but partial removal is possible.

Separately, `employee-logins.service.ts:129-134` withdraws in Identity but does not end the Work
membership or the employment link. The employment then keeps an "active holder", so a corrected
address is refused with `hasAnotherLogin`.

**Fix**

- Lock the account row, or recheck `unusedInvitation` inside one transaction that removes the roles.
- End the membership and the link in Work on withdraw.

### S2-8 Low: resend leaves older links valid

`resend()` (`:142`) issues a new link without revoking the outstanding ones. Up to 72 hours ×
number of resends of valid links can exist for one account.

**Fix:** call `revokeOutstanding` before issuing the new link.

### S2-9 Low (native sign-in disabled by default): silent code to a private-use scheme

`munaxa-identity/packages/config/src/native-clients.ts:22,43-58` allows reverse-DNS private-use
schemes in production. `native-sign-in.service.ts:164-170` issues the code with no user
interaction when the browser session is within the 5-minute re-authentication window.

Any app on the device can register the scheme. It starts its own PKCE flow (it owns the verifier)
and receives a code for the user's account without a prompt.

**Fix:**

- In production, require claimed https redirects (App Links / Universal Links).
- Or always show a consent or confirmation screen in `authorize`.

### S2-10 Low (off by default): refresh not bound to a client; revoke needs no authentication

- `rotate` (`:274-289`) passes the refresh token to `auth.refresh` with no check that it was issued
  to that native client. A browser session's refresh token can therefore be exchanged for JSON tokens.
- `revoke` (`:214`) needs no client authentication. It is harmless in effect, because you can
  only revoke what you hold.

**Fix:** record `clientId` with the refresh lineage and require it on rotation.

### S2-11 Low: the runtime role can create organisations

`migration.sql:73-116`: `identity_create_customer_organisation` is SECURITY DEFINER with EXECUTE
granted to `identity_app`, the API's runtime role. This weakens the earlier rule that a compromised
API cannot create organisations.

**Fix:** grant it to a separate operator role used only by the operator CLI.

### S2-12 Info: cost of `identity_identifier_elsewhere`

The function loops over every other tenant and sets `identity.tenant_id` for each one, so each add
costs O(number of tenants). Combined with S2-1 this is a slow-query amplifier.

**Fix:** use a global hashed identifier index.

### S2-13 Info: the directory exposes emails without MFA

`directory()` (`:191`) uses the `reader()` grant without MFA, and returns email, display name and
status. This is acceptable for membership readers, but note it in the data inventory.

### S2-14 Info: the organisation hint cookie

`__Host-mx_org` (HttpOnly, Lax, 180 days) is set once the password is accepted, including on the
MFA-challenge path. On a shared computer it reveals the last organisation used. It is not a
security boundary.

**Fix:** consider setting it only after MFA succeeds, and offer a "not my computer" option.

---

## Verified as sound

- **The acceptance route before the tenant is set.** `invitation-acceptance.controller.ts:87-115`:
  - The tenant comes only from `app_bound_tenant_of(issuer, org)` of the introspected token. No
    header or body value is used.
  - The route requires `principal.email`.
  - It runs with the principal's own grants under MFA withholding.
  - Cross-tenant: a token from organisation A cannot reach tenant B.
- **Email kept only when verified.** `session-revocation.ts:141-143` keeps `email` only when
  `email_verified === true`, the length is at most 254 and the format is valid, then lowercases it.
  Identity sets `email_verified` only from `emailVerifiedAt`, or from a federated identity with an
  external id.
- **Constant-time credential compare.** `organisation-http.ts:77` compares SHA-256 digests with
  `timingSafeEqual` and has no early exit. The current and next values are both checked. In
  configuration, `_NEXT` must be at least 32 characters, cannot be set without a current value,
  and cannot equal the current value.
- **Native sign-in.**
  - Redirects match exactly (`:123`).
  - `state` is required.
  - S256 is required with a 43-character challenge (`:139-142`).
  - The code is `secureToken(32)` and single use through an atomic `cache.delete` (`:232`).
  - Platform default: disabled (`infra/aws/stack/identity-native-sign-in.tf`).
- **Invitation link.**
  - `secureToken(32)` (256 bits).
  - 72-hour TTL.
  - Single use through the recovery flow.
  - The host comes from `IDENTITY_PASSWORD_RESET_URL`, never from a request header.
- **Email injection.**
  - The address regex excludes whitespace, `<`, `>` and `"`.
  - `displayNameOf` refuses control characters.
  - The body text is fixed and HTML-escaped.
- **Account creation.** The answer is the same `ACCOUNT_UNAVAILABLE` for "elsewhere" and for an
  SSO-owned domain. `completeProfile` never overwrites existing values.
- **Cross-tenant answers.**
  - `directory` and `member-admission` (`POST /identity/members`) confirm the account is active in
    the caller's own organisation.
  - `memberPlatformAccountsHandler` is scoped by the tenant filter and RLS.
- **Idempotency in `employee-login.use-case.ts`.** A retry reuses the active membership and the
  existing link (`changed:false`). A suspended membership is refused. A unique violation is mapped
  to conflict.
- **CSRF.**
  - Organisation API routes refuse browser requests (session cookie, `Origin`, `Sec-Fetch-Site`)
    and need a bearer token plus the product credential.
  - Work routes are bearer-only.
- **Logging.** No email addresses, names or tokens appear in Work or Identity logs. Logs carry ids
  and outcomes only.
- **Refresh reuse revokes the lineage.** This is pre-existing in `auth.refresh`. It was not
  re-verified in depth in this round.

## Tests run (throwaway resources only)

- **Identity** (`identity_review_test`, Redis db 9):
  - `organisation-accounts.http`, `native-sign-in`, `work-customer-create`, `email-messages`,
    `sign-in-page`, `organisation-roles.review`: 42 passed.
  - `row-level-security`: 16 passed, 1 failed on `_prisma_migrations` having no RLS. That table
    comes from the reviewer's `prisma migrate deploy` setup and is not a PR defect.
- **Work** (`work_review_test`):
  - `apps/api` `src/identity` + `src/tenancy`: 419 passed
  - `@work/identity`: 216 passed
  - `@work/config`: 120 passed
  - `membership-resolution` integration: passed
- **Manual probe:** the temp-table shadowing proof for S2-3.

## Not verified

- **Work `tenant-binding` integration test:** not run. It needs superuser `ALTER ROLE`, which
  would change the cluster-wide roles the walkthrough uses. I checked the function owner,
  configuration and grants by hand instead.
- **Platform `terraform test`:** not run, because terraform is not installed. The `.tf` changes
  were read only.
- **Live stack:** not rebuilt. No end-to-end email delivery or native-app round trip was tested.
- **S2-2 scope:** whether compensation and documents resolve own records through the primary
  link the same way payslips and leave do.

## Side effects

`pnpm prisma:generate` in `munaxa-identity` regenerated the Prisma client in `node_modules`.
That directory is untracked, so `git status` is clean. Both throwaway databases were dropped and
Redis db 9 was flushed. `git status` is clean in all three repositories, at heads `bb1a8b6`,
`5d8a5e9` and `24796fe`.

---

# Addendum 1: re-review of the fixes

| Repository | PR | Head re-reviewed | Merge base | Compared against |
| --- | --- | --- | --- | --- |
| munaxa-identity | #44 | `9fb07ec` | `ce214ae` | `bb1a8b6` |
| munaxa-work | #73 | `de73a83` | `85164a0` | `5d8a5e9` |
| munaxa-platform | #242 | `a8bf7c1` | `3285098` | `24796fe` |

Same rules as before:

- Nothing in the repositories was changed, committed or pushed. (The checkouts now sit at the new heads because of the author's own commits; the reflogs show this. `git status` is clean in all three.)
- All runtime checks ran on copies of the repositories, with the new heads checked out inside the copies.
- They ran against a **private, throwaway PostgreSQL 16 cluster and Redis**, on separate ports (55433 and 56379). Both were stopped and deleted afterwards.
- The walkthrough cluster was **not** started or touched. It was down when this round began.

## Verdict

**No Critical, High or Medium finding remains open in these PRs.**

- **Fixed:** twelve of the fourteen.
- **Still open, Low:** S2-4, enumeration. The new daily allowance does not limit the "address is in use elsewhere" answer. Once the allowance is spent, that answer becomes a silent oracle. Demonstrated below.
- **Accepted and documented:** S2-12 and S2-13. The runbook says the allowance limits how often S2-12's expensive check runs. That is not true (see A1-1).
- **New:** one Low (A1-2) and six Info notes.
- **Outside these PRs:** one Medium (P-1) that predates them, for the owner to schedule.

## Status of review 02 findings

| ID | Status | Evidence |
| --- | --- | --- |
| S2-1 squatting | **Fixed** | `identity_identifier_elsewhere` now counts only accounts in use (`migration.sql:59-72`). A `NULL` `created_by` counts as in use: `coalesce(..., false)` makes a null inviter "not unused". First use of a link is refused if the address is in use elsewhere (`password-recovery.ts:353`). Resend and add also refuse an unused invitation here once the address is in use elsewhere. Allowance: 200 new accounts per day. The email names the organisation. Suite S2-1 passed. |
| S2-2 self / other's account | **Fixed as scoped** | Identity: the caller's own address is refused in `accountFor`. `assign` now checks self-assignment before the "already held" shortcut (`organisation-roles.service.ts:304-307`). Work: refuses the caller by address (API) and by workforce user (use case); refuses accounts already in use (`refuseTaken`) and undoes Identity's half. A new link is primary only when the member has no other link. Residual: an org admin can still give an unlinked job a login at a mailbox they control. That is inherent to the feature, and `work-org-admin` can already give roles to such an account, so it is not an escalation (Info). |
| S2-3 resolver `search_path` | **Fixed** | New migration `20261130140000_resolver_search_path` rebuilds all three resolvers as `work_membership_resolver` with `search_path = pg_catalog, public, pg_temp` and schema-qualified tables. PUBLIC EXECUTE is revoked on the two bound functions. Checked on the throwaway DB: owner is the resolver, `proconfig` is right, PUBLIC cannot execute. The resolver has no CREATE on `public` afterwards. A role without a grant gets `permission denied`. **Repeat of the shadow attack as `work_app`:** `real\|` then `shadowed\|` (null), and also null with `set search_path = pg_temp, public`. `resolver-hardening` and `tenant-binding` integration tests passed; `tenant-binding` could not run in round 02. |
| S2-4 enumeration | **Open (Low)**, see A1-1 | |
| S2-5 audit order | **Fixed** | `account.created` is recorded straight after creation, before the role is tried. Suite test passed. |
| S2-6 orphan on conflict | **Fixed** (best effort) | Work's `undo` (`employee-logins.service.ts:191`) withdraws an account this request created, or removes a role this request gave. A failed undo is logged. See A1-6 for one narrow edge. |
| S2-7 withdraw race | **Fixed** | Identity revokes the links first, then re-reads the account and removes roles only if it is still unused. This is sound: `markConsumed` is a compare-and-swap on `revokedAt IS NULL AND consumedAt IS NULL`, and `revokeForUser` filters the same way. So either the link was consumed first (the account reads as in use, `emailVerifiedAt` set in the same unit of work) or the link is dead. Work's withdraw now ends the membership and every link in one transaction, so a corrected address can be added. Repeating it is harmless. |
| S2-8 resend old links | **Fixed** | `revokeOutstanding` runs before sending, in both resend and re-invite. |
| S2-9 private-use scheme | **Fixed** | `isNativeRedirectUri` returns false for anything but https in production. The Terraform validation accepts `https://` only, and a new tftest covers it (tftest not run: no terraform here). |
| S2-10 refresh binding | **Fixed** | A session is bound to its native client at redeem (cache, TTL = absolute session timeout). A rotation by any other client is signed out again and refused with `REFRESH_OTHER_CLIENT`. Test observed. Notes in A1-4. |
| S2-11 runtime role creates orgs | **Fixed** | EXECUTE is revoked from `identity_app`. `identity_operator` (NOLOGIN, no attributes) gets it, and the CLI connects through a separate `IDENTITY_OPERATOR_DATABASE_URL` that the service never reads. Checked three provisioning cases: (1) no role and no CREATEROLE: only the owner can execute; (2) migration role has CREATEROLE: the role is created and the migration role gets ADMIN on it, with SET and INHERIT false; (3) role already present: the grant only. `identity_app` cannot execute in any case. |
| S2-12 O(tenants) | **Accepted, documented**. The runbook claim is wrong (A1-1). | |
| S2-13 directory without MFA | **Accepted, documented** | The new `GET /identity/employments/{id}/login` has the same exposure; see below. |
| S2-14 organisation hint cookie | **Fixed** | The cookie is no longer set on the MFA-challenge path. It is set after the second factor (`mfa.controller.ts`) or after a full sign-in without MFA. |

## Requested checks

- **"In use" semantics, `NULL` `created_by`.** Correct: a null inviter counts as in use. Two differences between the SQL and TS `unusedInvitation`:
  - The SQL omits `status = 'active'`, although the comment says it matches exactly.
  - The header says "an operator's making" counts as in use. In fact `operator-invite:%` (the new customer's owner) is treated as unused, and only `operator:%` (SSO operator) counts as in use.

  See A1-3.
- **Other organisations' unused links refused under the account lock.** The refusal works (S2-1 suite). The lock is this organisation's account row only, so it does not serialise first use across organisations (A1-2).
- **200 per day.** The counter is atomic (`cache.increment`) and covers local and federated creation. Linking, resending and withdrawing are not counted. It does not cover the "elsewhere" answer (A1-1).
- **Organisation name in emails.**
  - It is HTML-escaped by `render` and is not in the subject.
  - Whitespace is collapsed, so there is no header or line injection.
  - Names with C0/C1 control characters or over 120 characters fall back to the neutral wording.
  - The name is set only by the operator (`identity_create_customer_organisation` and bootstrap scripts); no API route renames an organisation.
  - Unicode bidi controls get through (A1-5, Info).
- **Self-assignment before the shortcut.** Confirmed at `organisation-roles.service.ts:304`, and again in `accountFor` for the caller's own address, whatever role is requested.
- **Withdraw race and Work's withdraw that ends the membership.** Sound (see S2-7). Work ends links only after Identity has confirmed the account was never used and its links are dead.
- **`resolver_search_path` migration side effects.**
  - Revoking PUBLIC EXECUTE does not break the runtime: `work_app` is granted when it exists, and `deploy/aws/runtime-grants.sql` (`GRANT EXECUTE ON ALL FUNCTIONS` plus default privileges) covers a role created later.
  - The migration role keeps EXECUTE for `bootstrap-tenant.mjs`; the bootstrap suites passed.
  - `app_memberships_of` is still PUBLIC by design (ADR-0033): a role with no grants could call it and got 0 rows for an unknown id (A1-7).
- **Native session-client binding.** Works. Notes in A1-4.
- **`identity_operator` created in a conditional migration, and `IDENTITY_OPERATOR_DATABASE_URL`.** Safe in all three provisioning cases. The URL is read only by `operator-cli.ts` from `process.env`, through a one-connection pool. Without it, `work-customer-create` stops before changing anything. The runbook says to supply it as a per-task override from Secrets Manager.
- **`GET /identity/employments/{id}/login` (no MFA).**
  - No cross-tenant leak:
    - `ParseUUIDPipe` checks the id.
    - The query needs `identity.membership.read`, under the tenant filter and RLS, so another tenant's employment answers `hasLogin:false`.
    - The email comes from Identity's directory, scoped to the caller's own organisation, so an account of another organisation cannot be named.
  - It exposes the same data as `member-sign-ins` (S2-13, accepted).
  - It answers `hasLogin:false` for an id that does not exist, which is harmless.
- **Migration `20261130120000` edited in place.**
  - Safe for shared environments: neither `20261130120000_identity_account_invitations` (Identity) nor `20261130120000_bound_tenant_of` (Work) is on `origin/main`.
  - Any local database that applied the `bb1a8b6` version keeps the old function bodies and the old `identity_app` EXECUTE grant, and nobody is told: `prisma migrate deploy` does not re-apply an applied migration. This probably includes the walkthrough DB.
  - I could not check the walkthrough DB because its cluster was down, and I did not start it.
  - Reset that database, or re-run the two `create or replace function` statements and the grants by hand (A1-8).

## New findings

### A1-1 Low (S2-4 still open): the allowance makes the enumeration oracle silent instead of limiting it

**Where:** `organisation-accounts.service.ts`.

- `accountFor` asks `elsewhere` (`:285`) and the SSO-domain check *before* `withinDailyAllowance` (`:297`).
- An address in use elsewhere answers `409 ACCOUNT_UNAVAILABLE` and never touches the counter.
- A free address answers `201`, or `429 NEW_ACCOUNT_LIMIT` once the day is spent.

**Probe:** run in the copied suite against the throwaway DB, with the allowance spent and one address in use in another organisation:

```
REVIEW-PROBE known=409 ACCOUNT_UNAVAILABLE unknown=429 NEW_ACCOUNT_LIMIT counter=201
```

**What an attacker gets:** an admin (or a stolen session) can burn the 200 allowance, then test about 600 addresses a minute per tenant (the existing rate limit), about 864k a day. This creates no accounts and sends no email, so it is quieter than before the fix. For the same reason the runbook's line "the allowance above bounds how often [the elsewhere check] runs" (`docs/runbooks/organisation-roles.md:148`) is wrong. Work passes the difference through as `409 work.login_unavailable` versus `429 work.login_daily_limit`.

**Fix:** spend the allowance, or a separate daily allowance for lookups, on every add of an address that has no account in this organisation, *before* `elsewhere` and `connectionFor`. Once it is spent, answer `NEW_ACCOUNT_LIMIT` whatever the address. Correct the runbook.

### A1-2 Low: first use across organisations is not serialised

**Where:** `PasswordRecovery.complete` locks this organisation's account row (`:335`), then asks `#claimedElsewhere` (`:353`).

**Problem:** two invitations for the same address in organisations A and B, used at the same moment, each see the other as still unused. Both commit, and the address ends up in use in two organisations, which the rule is meant to stop. Only the mailbox owner can do this, so this is integrity only: no takeover.

**Fix:** take `pg_advisory_xact_lock(hashtextextended(identifier_normalized, 0))` in the same unit of work before `#claimedElsewhere`. Or enforce the rule with the planned global index of in-use addresses as a unique index.

### A1-3 Info: the SQL and TS definitions of "unused" differ

- **Status filter:** the SQL has no `a.status = 'active'`, so a *disabled* unused invitation elsewhere does not count as in use, while TS treats it as in use. The effect is harmless (it reserves less), but the comment says the two match exactly.
- **Operator-made owner:**
  - `operator-invite:` accounts (a new customer's owner) are "unused", so they reserve nothing. Another organisation can invite that address, and if the owner clicks that link first, the operator's onboarding link is refused.
  - This contradicts the migration header ("an operator's making" counts as in use).
  - Decide which behaviour is meant, then align the header, the runbook, or the `INVITERS` list.

### A1-4 Info: native binding notes

- **Check comes after rotation.** The binding is checked *after* `auth.refresh` has rotated the token (`:300`). A refresh token from someone else's session is consumed and the session signed out. Only the token holder can do this, so there is no new capability, but checking the binding first (from the token's session) would be cleaner.
- **One direction only.** A native client's refresh token presented at the browser refresh route is not checked.
- **Cache-only binding.** The binding lives only in the cache. Losing the cache (flush, eviction, failover without persistence) signs every native user out at the next refresh. This fails closed, but should be noted for operations.

### A1-5 Info: bidi controls in the organisation name

`organisationNameOf` (`messages.ts:142-146`) refuses C0 and C1 controls but lets through U+200E/F, U+202A-202E and U+2066-2069. These can reorder the sentence visually in mail clients. The name is set only by the operator, so the risk is low. Strip or refuse the Unicode `Cf` category.

### A1-6 Info: edge cases in Work's best-effort `undo`

**Race:**

1. Request R1 creates the account for employment E1.
2. Request R2, with the same address, links it to E2 and succeeds.
3. R1 then loses E1 to another login.

R1's `undo` withdraws the account it created. That removes every role and link, including what R2 relies on. R2's Work membership stays, but the person has no live link and no `work-employee` role until an admin resends and re-adds the role.

**Resend:** older links are revoked before the send. If the send fails, no live link exists until the 10-minute window passes.

**Fix:** in `undo`, withdraw only if Work has no active membership for the account.

### A1-7 Info: resolver migration notes

- **`app_memberships_of` keeps PUBLIC EXECUTE.** This is by design (ADR-0033). It is now safe from shadowing. Revoke PUBLIC when ADR-0033 is revisited.
- **Leftover CREATE if a run is aborted.** `grant create on schema public to work_membership_resolver` runs outside the `do` block. If a run aborts between the grant and the closing revoke outside a transaction, the NOLOGIN resolver keeps CREATE. This is harmless, but could be wrapped in the same block.

### A1-8 Info: edited migration in databases that already applied it

See "Requested checks" above. There is no risk to shared environments, but local databases drift without anyone being told. Applies to the walkthrough DB if it was migrated at `bb1a8b6`.

### P-1 Medium, predates these PRs (outside their scope): `employment-link.manage` lets an admin give themselves another person's job

- `employment-linking.use-case.ts` (`identity.link-employment` and `make-employment-primary`) has no check against the caller.
- It can demote the current primary job.
- `work-hr-admin` holds `employment-link.manage`. Its only payroll-area grant is `compensation:read`; it has no payroll or payslip grants.
- So an HR admin can link their own membership to the CFO's employment as primary and read the CFO's own payslips and leave through the employee portal.
- This is the path S2-2 fixed for employee-login, through a different command.
- **Fix:** apply the same caller check (`EMPLOYEE_LOGIN_IS_CALLER`) to link and make-primary, and audit with the actor.

## Tests run (private throwaway cluster)

- **Identity, `9fb07ec`, applied migration by migration as an ordinary migration role (CI style), Redis db 9 on the private Redis:**
  - Suites: `email-messages`, `organisation-accounts.http`, `native-sign-in`, `work-customer-create`, `organisation-roles.review`, `organisation-roles.http`, `password-recovery`, `mfa-http`, `row-level-security`.
  - Result: **101 passed, 0 failed**. The round 02 RLS failure is gone: it came from my `_prisma_migrations` setup.
  - Plus the A1-1 probe, added only to the copy.
  - Plus the three provisioning cases for `identity_operator`.
- **Work, `de73a83`, migrated with `pnpm db:migrate`:**
  - `resolver-hardening`, `tenant-binding`, `membership-resolution`, `bootstrap-binding`, `bootstrap-guard`, `bootstrap-tenant`: **80 passed**.
  - `@work/identity`: **264 passed**.
  - `apps/api` `src/identity` + `src/tenancy`: **445 passed**.
  - Plus a manual repeat of the shadow attack, and a PUBLIC-execute check with a role holding no grants.
- **Not run:** Platform `terraform test` (no terraform; HCL read only); the live stack.

## Cleanup

- The private cluster (`/var/tmp/review02-pg`) and private Redis were stopped and deleted.
- The repository copies in the scratchpad were deleted.
- The original checkouts were not modified by the reviewer.

---

# Addendum 2: follow-up PRs identity#45 and work#76

| Repository | PR | Head reviewed | Base (`origin/main`) |
| --- | --- | --- | --- |
| munaxa-identity | #45 | `148fffa` | `ad02e43` (squash of #44; same tree as the `9fb07ec` reviewed in Addendum 1) |
| munaxa-work | #76 | `e565527` | `87011c0` (squash of #73; same tree as the `de73a83` reviewed in Addendum 1) |

I read the diffs (`origin/main...FETCH_HEAD`) myself. Nothing was pushed to the PR branches, and nothing in the checkouts was modified (`git status` is clean). Runtime checks ran on scratchpad copies, against a new private throwaway PostgreSQL 16 cluster (port 55433) and Redis (port 56379). Both were deleted afterwards. The walkthrough was not touched.

## Verdict

**0 Critical, 0 High, 0 Medium, 3 Low, 5 Info.**

- **Addendum 1 items:** A1-1 to A1-6 are fixed. P-1 is fixed for the caller. What remains is narrower than before:
  - an unused invitation in this organisation can still be used to check another address for free (L-1);
  - the "one holder per job" rule is enforced in application code only, so two requests at once can both pass it (L-2).
- **A1-7 and A1-8** were not in these PRs' scope and are unchanged.

## Requested checks

### Daily allowance ordering, and whether 429 still leaks

**Fixed for new addresses.**

- `accountFor` now spends the allowance (`organisation-accounts.service.ts:290`) before the elsewhere check and the SSO-domain check, for every address with no account in this organisation.
- A refused (409) address spends the allowance too; the author's A1-1 test asserts it.
- Once the allowance is spent, an address in use elsewhere and a free address both answer `429 NEW_ACCOUNT_LIMIT`. The A1-1 suite passed.
- Before the allowance is spent, 201 against 409 still tells the two apart. That is inherent to the neutral refusal, and is now capped at 200 addresses per organisation per day.
- 429 leaks nothing else: the only checks before it are this organisation's own account and the caller's own address.

**Not covered: an existing unused invitation here** (see L-1). Account counts per path:

- An existing account here never spends the allowance.
- When it is an unused invitation, `accountFor` still asks `elsewhere` (`:279`) for free.

### First-use advisory lock

**Correct.**

- `#claimedElsewhere` runs `pg_advisory_xact_lock(hashtextextended('identity:first-use:' || identifier_normalized, 0))` (`password-recovery.ts:510`) before asking `identity_identifier_elsewhere`.
- The lock is taken inside the `complete` unit of work: `withTenant` joins the ambient transaction (`prisma.service.ts:67-79`). It is therefore held until the token is consumed, the password set and `email_verified_at` committed.
- The function is plpgsql and volatile, so the second waiter's query takes a new snapshot after the first commits. It sees the address in use and is refused.
- The key is the address only, not the tenant, which is what serialises across organisations.
- No deadlock is possible. Each transaction holds only its own organisation's account row lock and then waits on the advisory lock. Nobody waits on another organisation's row.
- A hash collision only adds serialisation.
- The concurrent A1-2 test passed (`[200, 400]`).

**Remaining gap (Info I-1):** the lock covers first use of an invitation only. An operator's `work-customer-create` (whose owner now reserves the address at creation) running at the same moment as another organisation's first use is not serialised with it.

### New `identity_identifier_elsewhere` migration (`20261201090000`)

**Sound.**

- Run on the throwaway DB as an ordinary migration role:
  - owner `identity_mig`
  - `prosecdef = t`
  - `proconfig {search_path=public, pg_temp}`, with `pg_temp` last and `pg_catalog` implicitly first
  - ACL `{identity_mig=X, identity_app=X}`, PUBLIC revoked
- `create or replace` keeps the owner and does not reset grants. The migration also re-applies the revoke and the grant.
- The context restore (`set_config(..., v_ctx)`) is unchanged.
- The only change is the inviter list: `operator-invite:` is removed from the "reserves nothing" side.

**SQL against TS `reservesAddress`:** they match. Neither looks at status.

- **Null `created_by`:**
  - TS: `startsWith` gives `undefined`, so `some()` is false and the address is reserved.
  - SQL: the null `LIKE` makes the conjunction null or false, `coalesce` gives false, `not` gives true, so the address is reserved.
- **`LIKE` patterns** contain no `_` or `%` inside the prefixes. Both sides are case-sensitive.
- **Federated accounts** (`identity_source <> 'local'`) and accounts with a null password hash reserve on both sides.
- **Test coverage:** the author's A1-3 test compares the two over 5 inviters × status × verified × chosen. It does not cover `federated`, a null `password_hash` or a null `password_updated_at`. By reading the code, both sides agree on those too.

**Info I-2:** `reservesAddress` is used only by that test, not by production code. The production paths still use `unusedInvitation`, which checks *this* account and correctly includes `operator-invite:` and `status = 'active'`. So the TS function is a specification mirror. Keep it next to the SQL, or have a production path call it, so the two cannot drift silently.

### P-1 refusals in `link-employment` and `make-employment-primary`

**Fixed for the caller.**

- `isCallersMembership` (`identity-context.ts`) compares the *stored* membership with the request context. It matches on workforce user id (`context.userId`, set by `tenant.middleware.ts:107` from the resolved membership's `workforceUserId`) **or** membership id (`:108`).
- Nothing the request names is compared. The membership is loaded by id from the store, so the case of the UUID in the URL cannot matter: both sides are database values.
- `link-employment` (`:72`) refuses the caller's membership.
- `make-employment-primary` (`:170`) loads the owner of the link and refuses when it is the caller. So an admin cannot promote a link of their own that already exists.
- A system or machine context is never "the caller". Those contexts carry no person.

**Bypasses tried:**

- **Different membership of the same user:** blocked, because the workforce user id matches whichever membership row is used. The employee-login path checks by user too (`refusalFor`).
- **Unlinking one's own primary so that another link becomes primary:** not possible. Unlink does not auto-promote, and own-record reads use the primary link only (`payroll-audience.ts:39`, `identity.primary-employment-for-membership`).
- **Linking the job to an account the admin controls under a second identity:** not possible with `employment-link.manage` alone. Making a second account needs `membership.manage` (`work-org-admin`), which already grants roles. Covered by the S2-2 residual note.
- **Linking another person's job to another member:** now refused when the job has an active holder (`holders.some(h => h.id !== membership.id)`).
- **Race on that check:** see L-2. It cannot be used to attach the job to the caller.
- **Links made before this fix:** an admin who already holds a secondary link to someone else's job cannot promote it now. The link still exists, though (I-3).

### A1-6 withdraw safety check

**Fixed, with one logging gap.**

- `undoAdd` (`employee-logins.undo.ts`) withdraws an account this request created only when `identity.account-membership` answers "no active membership in this tenant". Otherwise it leaves the account alone.
- The query is guarded by `membershipManage`, which the caller holds.
- The window between this check and the withdraw is now small. A concurrent join that commits in between can still be undone (Info, I-4).
- **L-3, logging gap:** when the query itself fails (`member.ok === false`), `undoAdd` does nothing and still returns `true` (`:29-35`). The orphan account, with its role and its live link, is therefore not logged as `undo failed`.

**Identity side, `releaseSend` after a failed send:**

- It deletes exactly the `claimSend` key (`cacheKey('oidc','invite', sha256(tenant\naddress))`).
- It runs only when nothing was sent.
- No email reached anyone, so freeing the window does not enable spam.

## Findings

### L-1 Low: free elsewhere polling through an existing unused invitation (what is left of S2-4)

**Where:** `accountFor` (`organisation-accounts.service.ts:276-283`). For an address that already has an unused invitation in this organisation, it asks `elsewhere` and answers 409 or 200 without touching the allowance.

**Probe** (scratch copy of the suite, throwaway DB):

```
REVIEW-PROBE2 first=201 before=200 already-invited after=409 ACCOUNT_UNAVAILABLE counter 1->1
```

**Impact:** one unit of allowance buys unlimited checks on one address. Up to the 600-per-minute rate limit, an admin can watch whether that address starts signing in anywhere else on Munaxa. The number of watched addresses grows by up to 200 a day.

The same branch also re-sends the invitation whenever the 10-minute window has passed. That allows up to 144 emails a day to each watched address. Each email names the inviting organisation, so the volume is attributable. This predates #45.

**Fix:**

- Ask `elsewhere` on this branch only when an email would actually be sent, that is, after `claimSend` succeeds. Otherwise answer `already-invited`.
- Or cache that address's elsewhere answer for the day.
- Consider a per-address daily cap on reinvites.

### L-2 Low: "one holder per job" is a check-then-insert, not a constraint

**Where:** `link-employment` (`:73-79`) and `add-employee-login` (`refusalFor`) both read `activeForEmployment` and then insert.

**Why it races:** `employment_link` has unique indexes only on `(tenant, membership, employment)` and on one primary per membership (`20260805120000_workforce_identity/migration.sql:191-201`). Nothing makes an employment unique across memberships. Under READ COMMITTED, two concurrent requests that link one unheld job to two different memberships both pass the check, and the job ends up with two holders. The second holder can then read the first's payslips and leave if the link is primary.

**Severity:** this needs two writes at the same moment, and it cannot put the job on the caller's own membership. It is an integrity gap, not an escalation for the caller.

**Fix:** add a partial unique index such as:

```sql
create unique index employment_link_one_holder
  on employment_link (tenant_id, employment_id)
  where status = 'linked' and deleted_at is null;
```

Do this only if a job really has at most one holder. Otherwise, take a row lock or advisory lock on the employment id in both handlers.

### L-3 Low: `undoAdd` reports success when it could not check

See "A1-6 withdraw safety check" above. When `member.ok === false`, it returns `false` (or logs) and skips the withdraw, but currently nothing is recorded. The operator then never learns about a leftover account that has a role and a live link.

### Info

- **I-1:** the first-use lock does not cover an operator creating an owner at the same moment as another organisation's first use. Both paths are operator- or mailbox-driven. Take the same advisory lock in `work-customer-create` before its elsewhere check.
- **I-2:** `reservesAddress` has no caller in production. It is a test mirror of the SQL, and the test does not cover federated accounts or null hashes or timestamps. These are correct by reading the code, but untested.
- **I-3:** links made before this fix, attaching an admin to another person's job, are untouched. Run a one-off query for links where the linked membership's user also holds `employment-link.manage` or `membership.manage` and the employment has another active holder or none, and review the results.
- **I-4:** the `undoAdd` membership check is narrower but still check-then-act. It is acceptable for best-effort clean-up.
- **I-5:** the OIDC-client invitation path (`oidc-accounts.service.ts`, first-party product back ends with client credentials) has no elsewhere check and no daily allowance. It predates these PRs and is reachable only by trusted clients. Listed so the asymmetry is a decision someone makes, not something nobody noticed.

## Tests run (private throwaway cluster, copies of the new heads)

- **Identity `148fffa`:** migrations applied one by one as an ordinary migration role. Suites:
  - `email-messages`, `organisation-accounts.http` (including A1-1, A1-2, A1-3 and A1-6), `native-sign-in`, `work-customer-create`, `organisation-roles.review`, `organisation-roles.http`, `password-recovery`, `mfa-http`, `row-level-security`
  - Result: **105 passed**.
  - Plus the L-1 probe, added in the copy only.
- **Work `e565527`:** migrated with `pnpm db:migrate`.
  - `@work/identity`: **266 passed**.
  - `resolver-hardening`, `tenant-binding`, `membership-resolution`: **34 passed**.
  - `apps/api` `src/identity`, `src/tenancy`, `src/payroll`, `src/leave`: **512 passed**.
- **Not run:** a Postgres-backed concurrency probe for L-2 (rated on the schema and code), and the live stack.

## Cleanup

- The private cluster (`/var/tmp/review02-pg`), the private Redis and the scratchpad copies were deleted.
- Repository checkouts are at `148fffa` and `e565527` and clean.

---

# Addendum 3: identity#46 (L-1) and work#78 (L-2, L-3, I-3 docs)

| Repository | PR | Head reviewed | Base (`origin/main`) |
| --- | --- | --- | --- |
| munaxa-identity | #46 | `b3b0484` | `d95b12c` (same tree as `148fffa`) |
| munaxa-work | #78 | `6b2ca16` | `904402f` (#76 merged; it also contains #74, #75 and #77, which are outside this review) |

I read the diffs myself (`origin/main...FETCH_HEAD`).

- Nothing was pushed, and the checkouts are clean.
- Runtime checks ran on scratchpad copies against a new private throwaway PostgreSQL 16 cluster (port 55433) and Redis (port 56379), all deleted afterwards.
- Work's one-holder migration was also run as a non-superuser `NOBYPASSRLS` owner, which is how it is deployed.

## Verdict

**0 Critical, 0 High, 0 Medium, 3 Low, 3 Info.**

**Fixed:**

- **L-1:** fixed. Every route that asks the "elsewhere" question now pays for it first.
- **L-3:** fixed.
- **L-2:** fixed. The database now enforces one holder per job.

**New:**

- **L-A:** how the L-2 fix handles the index refusal turns an aborted transaction into a "commit". That commit silently rolls back, and events from the rolled-back writes are still dispatched. Demonstrated below.
- **L-B:** the migration's friendly duplicate check, and the operator queries in the docs, see no rows when run as the deployed owner. The migration still fails safely.
- **L-C:** a second add within ten minutes of an `ACCOUNT_UNAVAILABLE` answers 200 and gives the role. That contradicts the gate's stated guarantee, and Work then links a job to a login that can never be used.

## Identity: the new gate (`reinvite`, `organisation-accounts.service.ts:371-385`)

**Order** (for both add, `:148`, and resend):

1. Ten-minute window (`claimSend`). If it is closed, the answer is `recent` and nothing else is asked.
2. Per-address daily count, incremented *before* the check: more than 5 answers `429 INVITED_RECENTLY` (`:379`).
3. Organisation allowance: `429 NEW_ACCOUNT_LIMIT`.
4. Only then `elsewhere`: `409 ACCOUNT_UNAVAILABLE`.

A gate refusal keeps the window closed.

**Still probing without spending?** No.

- `.elsewhere(` is now called only at:
  - `:314`, the new-address path, after the allowance;
  - `:381`, the gate;
  - the operator command.
- `identity_identifier_elsewhere` is called directly only by first use of a link (`password-recovery.ts:512`). Only the mailbox owner can reach it.
- The free poll in L-1 is gone. Every "elsewhere" answer costs one window, one of the 5 per address, and one of the organisation's 200.
- So probes are capped at 5 per address and 200 per organisation per day, at most one per address every ten minutes, unless a give-back reopens the window (below).

**Probe** (copy of the suite, throwaway DB, one unused invitation, adds repeated):

```
create=201:invited:role withinWindow=200:already-invited free=200:reinvited
elsewhere=409:ACCOUNT_UNAVAILABLE elsewhereAgainWithinWindow=200:already-invited:role
cap0..cap2=409:ACCOUNT_UNAVAILABLE cap3=429:INVITED_RECENTLY cap4=429:INVITED_RECENTLY
```

That is 5 passes through the gate per address per day (free, elsewhere, cap0, cap1, cap2), then 429.

**Can a 429 or 409 leak anything?** Only one thing, and it is inherent.

- Both 429s are decided before `elsewhere`. `INVITED_RECENTLY` depends only on this organisation's own counters.
- Once the window is closed, every answer is `200 already-invited` (add) or `429 INVITED_RECENTLY` (resend), whatever the address's state elsewhere.
- The only answer that depends on another organisation is the 409 itself, which the caps now ration.

**Give-back paths:**

- **Role refused after the gate claimed the window** (`:159`): the window is released and the email was not sent. The per-address count and the allowance are *not* refunded, which is the conservative choice. A retry costs another of the 5.
- **Send failure** (`deliverIfNeeded` `:408`, and resend): the window is released, and nothing reached the mailbox.
- **Gate refusals** (409, both 429s): the window stays closed.

All three are correct. A give-back can reopen the window early, but the 5-per-day count still bounds it.

### L-C Low: within the window after a 409, add answers 200 and gives the role

**What happens:** after `elsewhere` refuses, the window stays closed. The next add in the same ten minutes takes the `recent` branch:

- it never reaches `elsewhere`;
- `roles.assign` runs (the probe shows `:role` on `elsewhereAgainWithinWindow`);
- it answers `200 already-invited`.

**Why it matters:**

- **The gate's guarantee is broken.** The code comment at `:146-147` says "an address in use elsewhere gets no role here either"; the probe shows otherwise.
- **The account cannot be used.** First use of its link is refused, so no access is gained.
- **Work's add-employee-login treats `already-invited` as unused.** It therefore admits the membership and links the job to an account that can never sign in. Because of L-2's index, that dead login now holds the job until an admin withdraws it.

**Fix:** on the `recent` branch of add, do not assign the role, and answer with a code that does not promise a delivered invitation.

- Or remember the gate's last refusal for the length of the window (keyed like `claimSend`) and repeat it.
- Repeating it leaks nothing new: the same caller already received that 409.

## Work: `20261130170000_employment_link_one_holder`

**Index:**

- `create unique index employment_link_one_holder_key on employment_link (tenant_id, employment_id) where status = 'linked' and deleted_at is null`.
- It is scoped per tenant, and the same employment id in another tenant is independent. The author's integration test and my run confirm this.
- An index is not subject to RLS, so it constrains every row, which is what is wanted.
- It is built without `CONCURRENTLY`, so it holds a SHARE lock and blocks writes to `employment_link` while it builds. For a table this size the block lasts seconds or less, and `CONCURRENTLY` cannot run in a migration transaction anyway. Acceptable.

**Pre-check on a populated database (L-B below):** I dropped the index on the throwaway DB, inserted two live links for one job (bypassing foreign keys), then applied the migration file:

```
as work_owner (owner, NOBYPASSRLS, FORCE RLS):
  ERROR: could not create unique index "employment_link_one_holder_key"  DETAIL: Duplicate keys exist.
as superuser:
  ERROR: employment_link_one_holder: 1 job(s) are linked to more than one member; unlink the extra holders first
```

**Is it safe on a populated Testing database?** Yes.

- Either way nothing is changed: the index build itself refuses duplicates.
- After the duplicates were removed, re-applying the file succeeded.
- A failed run leaves a failed row in `_prisma_migrations`. It has to be cleared with `prisma migrate resolve --rolled-back` before redeploying. That is worth one line in the runbook.

### L-B Low: the duplicate pre-check and the operator queries see nothing under FORCE RLS

- `employment_link` has `ENABLE` and `FORCE ROW LEVEL SECURITY` (`app_protect_table`). The deployed migration owner is `NOBYPASSRLS`, and no `app.tenant_id` is set.
- So the `do $$` count (and the duplicate and I-3 queries in `docs/ADMINISTRATION.md`, which say "run it as the migration owner") return **0 rows**. The owner query above returned `0`, while the same query as superuser returned `1`.
- **Migration consequence:** it fails with Postgres's generic message, not the explanatory one. No safety impact.
- **Operator queries consequence:** an operator following the docs gets an empty list and concludes there are no duplicates and no self-made links. That is false reassurance for I-3 in particular.

**Fix:**

- Run the queries tenant by tenant (`set_config('app.tenant_id', ...)` in a loop over `tenant`).
- Or run them as a role with `BYPASSRLS`, and say so in the docs.
- Have the migration's pre-check loop the same way, or drop it and rely on the index error.

### 23505 mapping

- The module-level mapping is exact. `isAnotherHolder` requires `code === '23505'` **and** `constraint === 'employment_link_one_holder_key'`, and any other error is rethrown (`employment-link-holder.ts`).
- Through the real `pg` repository, the error carries that `constraint`. The author's integration test confirms it.
- At API level, `employee-logins.service.ts:130` still maps **any** 23505 to `work.employment_has_login`, and `member-admission.controller.ts` does the same. This predates #78 (M-4). It does not swallow anything: the request still fails with 409 and Identity's half is undone. But it would misname, for example, a race on the one-primary or membership indexes (I-α).

### L-A Low: an index refusal "commits" an aborted transaction and dispatches rolled-back events

**Where:** `insertHeldLink` catches the 23505 *inside* the unit of work and returns false. The handlers then return `conflicted(...)` as a normal result.

**Why that goes wrong:**

1. `PostgresUnitOfWork.execute` (`packages/persistence/src/postgres-unit-of-work.ts:48-50`) therefore runs `commit` on a transaction PostgreSQL has already aborted.
2. That `commit` does not throw. I confirmed with node-pg on the throwaway cluster that it returns command `ROLLBACK` and the rows are gone.
3. Then `dispatcher.dispatch(collected)` runs with the events collected *before* the failed insert.

**Probe** (copy of the module, real repository and unit of work):

1. The holder of job J was suspended.
2. Another member, who already had a primary job, was linked to J as primary.
3. `demoteIncumbent` ran (`employment-linking.use-case.ts:91`), then the insert hit the index (`:106`).

Result:

```
result={"ok":false,"error":{"kind":"conflict","reason":"identity.employment_has_another_login"}}
dispatched=["identity.employment-link.primary-changed"]   taker_primary_still=<the original job>
```

The demotion was rolled back, but its event was dispatched.

**The same happens in `add-employee-login`.** Events from `resolveUser` and `membershipFor` (admit or readmit) are collected before `link`.

**When it triggers:** it is not just a race. Because `activeForEmployment` still sees only *active* holders, it triggers **every time** the job's holder is suspended or ended (the new behaviour, below).

**Impact today:** none observable. The only in-process subscriber is `onMembershipEnded`, and neither path emits that event before the insert. It is a latent integrity bug: the next subscriber added to a link or admission event (audit, notifications, payroll grouping) would act on facts that never committed.

**Fix (any one of these):**

- Wrap the insert in `SAVEPOINT` / `ROLLBACK TO SAVEPOINT`, and clear the events collected after the savepoint.
- Or throw a typed error out of the unit of work, so it rolls back properly, and map it to the conflict outside.
- And in any case, make `PostgresUnitOfWork` treat a `commit` that returns `ROLLBACK` as a failure, never dispatch, and throw. That also protects every other handler from the same pattern.

### Behaviour change: a suspended or ended holder still blocks the job

- **Confirmed.** The index counts any live link whatever the member's status, and ending a membership does not unlink its jobs (`on-membership-ended.ts` closes portals and delegations only).
- **Security:** this is fail-safe, and an improvement. A departed or suspended person's job, with its payslip history, can no longer pass to a new holder without a deliberate, audited unlink.
- **Usability (I-β):**
  - `GET /identity/employments/{id}/login` and the handlers' first read use `activeForEmployment` (active only), so the job card says `hasLogin:false` while an add is refused with "another member already holds this job".
  - Work's own withdraw ends links explicitly, so that path is fine.
  - Fix: have the read report a non-active holder, and make the refusal say the holder is suspended or ended.

### L-3 undo failure path

**Fixed.**

- `undoAdd` now returns `false` when the membership check is not `ok` (`employee-logins.undo.ts:32`).
- It returns `false` from the catch when Identity cannot be reached.
- Both callers record `undo failed` with the Identity account id (no PII).
- An account whose membership is unknown is neither withdrawn nor reported as undone.

### I-3 docs

- The query uses `created_by = workforce_user_id::text`. That is correct: `actorOf()` writes `context.userId`, the workforce user id, for a person.
- The guidance (a row is not proof; check Identity's `authz.role.*`) is sound.
- **Limitation:** it finds only links the holder created *themselves*. A pair of admins linking each other is not listed.
- It is subject to L-B.

### Info

- **I-α:** API-level broad 23505 → `employment_has_login` mapping (predates #78, M-4). It misnames, but swallows nothing.
- **I-β:** the job card and the refusal disagree about suspended or ended holders (above).
- **I-γ:** the in-memory store's one-holder rule ignores `deleted_at` and tenant. That affects tests only. The Postgres integration test covers the real index.

## Tests run (private throwaway cluster, copies of the heads)

- **Identity `b3b0484`:** migrations applied as an ordinary migration role. Suites:
  - `organisation-accounts.http` (including the L-1 tests), `email-messages`, `password-recovery`, `work-customer-create`, `organisation-roles.http`, `organisation-roles.review`, `row-level-security`, `native-sign-in`, `mfa-http`
  - Result: **110 passed**, plus the gate-sequence probe (copy only).
- **Work `6b2ca16`:**
  - `db:migrate` as superuser, and separately as a `NOBYPASSRLS` `CREATEROLE` owner (both clean).
  - The populated-database pre-check probe and the node-pg COMMIT-after-abort probe.
  - `@work/identity`, including `employment-link-one-holder.integration`: **270 passed**.
  - Resolver, binding and membership integration: **34 passed**.
  - `apps/api` `src/identity`, `src/tenancy`, `src/payroll`, `src/leave`, `src/workflow`: **873 passed**.
  - The L-A handler probe (copy only, deleted afterwards).

## Cleanup

- The private cluster, Redis and the scratchpad copies were deleted.
- Repositories are at `b3b0484` and `6b2ca16` and clean.

---

# Addendum 4: re-review of the Addendum 3 fixes (identity#46 `8bd35cb`, work#78 `c384c0d`)

## Scope and method

Diffs read myself:

- **Identity:** `b3b0484..8bd35cb`, one commit.
- **Work:** `6b2ca16..c384c0d`, two commits. The second only regenerates `openapi.json`.

How I checked:

- Nothing was pushed, and both checkouts are clean.
- All runtime checks ran on scratchpad copies against a new private throwaway PostgreSQL 16 cluster (port 55433) and Redis (port 56379). Everything was deleted afterwards.
- Because the L-A change touches every module, I ran **the whole Work test suite** (`pnpm test`, 52 turbo tasks) against that cluster, not just the identity suites.

## Verdict

**0 Critical, 0 High, 0 Medium, 1 Low, 2 Info.**

L-A, L-B (the migration), L-C, I-α, I-β and I-γ are fixed. What remains:

- **One Low, new:** the operator-query procedure that L-B added to the docs can stall all of Work while it runs (L-D).
- **Two Info:** the window case you asked me to rate (I-δ), and a mislabelled 409 (I-ε).

## L-C: refusal remembered for the window, fixed

**Code:** `organisation-accounts.service.ts:374-390`.

**How it works:**

1. When the gate refuses, it stores the reason under `reinvite-refused:<sha256(tenant\naddress)>`, with a TTL of one window.
2. Inside the window, `reinvite` returns that stored reason instead of `recent`.
3. A new claim (window open again) deletes the stored reason before the gate runs.

**Probe** (copy of the suite, throwaway DB):

```
elsewhere=409:ACCOUNT_UNAVAILABLE elsewhereAgainWithinWindow=409:ACCOUNT_UNAVAILABLE resendWithinWindow=409:ACCOUNT_UNAVAILABLE
```

No role was given on the repeat, and resend repeats the 409 too.

**What it leaks:** nothing new. The stored reason goes only to callers of the same organisation, about the same address, and they were just given that answer.

**Two edge cases, both fail-safe in practice:**

- If the cache cannot be read, the code falls back to `recent`, which is the pre-fix behaviour.
- Between a successful claim and the write of the stored reason there are a few milliseconds. A concurrent add in that gap still gets `recent`.

### I-δ Info: re-add inside a window opened by a successful send

**Probe:**

```
reinviteOk=200:reinvited afterSuccessWithinWindow=200:already-invited:role
afterSuccessNowElsewhereWithinWindow=200:already-invited:role   roles=work-employee,work-hr-officer
```

**What happens:** within ten minutes of a successful send, add still answers `already-invited` and gives the requested role. That holds even if the address started being used in another organisation in the meantime.

**Why it is only Info:**

- The address passed the elsewhere check at most ten minutes earlier.
- The account cannot be used once the address is in use elsewhere: first use of the link is refused (A1-2), so the role grants no access.
- The organisation roles API already lets this admin give any role to any account in their own organisation, unused invitations included, with no elsewhere check. So this path gives nothing new.
- On the Work side, the result is at worst a dead login holding a job. An admin can withdraw it.

**No change needed.** Optionally, record the window's outcome as `sent` and leave the role untouched on `recent`.

## L-A: `PostgresUnitOfWork` checks the commit result, fixed

**The change:**

- **Unit of work** (`packages/persistence/src/postgres-unit-of-work.ts:64-67`): when `commit` answers anything but `COMMIT`, nothing is dispatched. A refusal (`ok === false`) is returned unchanged; any other result throws `TransactionRolledBackException`.
- **Identity handlers:** they no longer catch the one-holder violation inside the transaction. `refusingAnotherHolder` wraps the whole `unitOfWork.execute` and turns that violation, and only that one, into the conflict *outside*. The transaction rolls back properly.

**Probe:** the same Postgres-backed probe as in Addendum 3. The job's holder is suspended; the incoming member's current primary is demoted first; then the insert is refused.

```
result={"ok":false,"error":{"kind":"conflict","reason":"identity.employment_has_another_login"}}
dispatched=[]   taker_primary_still=<the original job>
```

### Blast radius

I listed every `catch` in module production code (`packages/modules/*/src`, excluding tests and fixtures) and every `unitOfWork.execute` call in `apps/api/src`.

**Catches inside a unit of work:** there are seven:

- attendance `ingest` and `define-policy`
- compensation `one-time` and `insertRecurring`
- leave `writeDays`
- onboarding `startOnce`
- payroll `open-period`

All seven share one pattern:

- they catch only a specific SQLSTATE (23505 or 23P01) and return a refusal shaped `ok: false` (`conflicted`, compensation and leave `refuse`);
- they rethrow anything else.

So they still return the same refusal. The only difference is that events collected before the failure are no longer dispatched, which is correct: those writes are gone.

**Retry paths:** attendance's and onboarding's `*_race_lost` retries run a **new** unit of work outside the failed one, so they are unaffected.

**Savepoints:** compensation import uses `withSavepoint` (`rollback to savepoint`), which leaves the transaction healthy. It still answers `COMMIT`.

**API-level callers:** none of the four `unitOfWork.execute` callers in `apps/api/src` catches anything.

**Conclusion:** no handler becomes a 500 and no event is wrongly lost. The only work that now throws is work that swallowed an aborted statement and claimed success, and that work previously "committed" nothing while reporting success. Turning that into an error is the intended fail-closed change.

**Full suite:** **52/52 tasks, 6,452 tests passed, 0 failed.**

### The career test change

`career-exactness.integration.test.ts` caught the impossible-date error *inside* the unit of work and returned a string. Under the new unit of work that throws `TransactionRolledBackException`. The test now lets the error leave the unit of work and classifies it outside.

This is a test-only change. Career production code has no such catch (none in the listing), and the assertion is the same: the impossible day is refused, not rolled into the next month.

## L-B: migration pre-check, fixed

**The change:** `20261130170000_employment_link_one_holder/migration.sql:25-34`. Inside a single `do $$ ... $$` statement:

1. `alter table employment_link no force row level security`
2. the duplicate count
3. `force` restored
4. then the raise, if there are duplicates

### Atomicity

A `DO` block is one statement. If anything in it fails, the whole statement is rolled back, including the `NO FORCE`.

Proof as the deployed-style owner (non-superuser `work_owner`: NOBYPASSRLS, CREATEROLE, owns the table):

- **Populated database (two live links for one job):** the migration now stops with the explanatory error, and FORCE is still on afterwards:

  ```
  ERROR: employment_link_one_holder: 1 job(s) are linked to more than one member; unlink the extra holders first
  force after failure: true
  ```

- **Clean database:** the migration succeeds; afterwards FORCE is on, RLS is on, and the index exists.

- **Visibility while it runs:** I ran the same `NO FORCE` / sleep / `FORCE` `DO` block in one session.
  - Another session reading `pg_class` saw `relforcerowsecurity = t` (the uncommitted change is invisible).
  - A query on `employment_link` from another session blocked, then hit `lock_timeout`: `ALTER TABLE` holds ACCESS EXCLUSIVE until the statement ends.

### Why it is safe

- The application role `work_app` is not the owner. `NO FORCE` only exempts the owner, so the policies never stop applying to the runtime role, even in the moment.
- The lock is held only for one grouped count. Downtime should be negligible.
- The runbook now covers `prisma migrate resolve --rolled-back` after a refused run.

## L-D Low (new): the documented every-tenant query locks Work out for its whole duration

**Where:** `docs/ADMINISTRATION.md:~305-318`.

**What the docs say:** to see every organisation, open a transaction, `alter table employment_link no force row level security; alter table tenant_membership no force row level security;`, run the query, then `rollback`.

**The problem:**

- Both `ALTER`s take **ACCESS EXCLUSIVE** locks, which last until the rollback.
- `tenant_membership` is read on every authenticated Work request (membership resolution in `tenant.middleware.ts` through the resolver functions).
- So while that transaction is open, every Work request queues.
- If the operator's session stalls, or is left idle in the transaction (a GUI client, a paste that stops at the query), Work is effectively down until the session ends.

The docs warn that the tables are locked and say to run it "as one script", but they set no timeout.

**If someone commits by mistake:** FORCE stays off, but only for the owner role. `work_app` is still bound by the policies, so this is not a tenant-isolation break. It does leave the owner reading across tenants until FORCE is restored.

**Fix:** document a procedure with no DDL. For example, a `do` block that loops over the tenants, calls `set_config('app.tenant_id', t, true)` for each, and collects rows into a temp table or `raise notice`.

Or at least prefix the script with:

```sql
set local lock_timeout = '2s';
set local statement_timeout = '30s';
set local idle_in_transaction_session_timeout = '60s';
```

and say to run it in a quiet period.

## I-α, I-β, I-γ

- **I-α: fixed.** `employee-logins.refusals.ts:75-82`:
  - only `employment_link_one_holder_key` and `employment_link_membership_employment_key` map to `work.employment_has_login`;
  - any other 23505 maps to `409 work.member_conflict` ("try again");
  - nothing is swallowed, and the request still fails and undoes Identity's half.
- **I-ε (Info):** `employment_link_membership_employment_key` means *this same member* already holds the job, for example a concurrent double submit. It is reported as "a different person". Ideally it would be idempotent success, or the generic conflict. It is a mislabel, not a security issue.
- **I-β: fixed.**
  - The job card read uses the new `holderOfEmployment`: a live link, any membership status, tenant-filtered explicitly and by RLS.
  - It returns `memberStatus`, so a suspended or ended holder shows as a holder.
  - The OpenAPI document was regenerated.
  - The refusal and the card now agree.
- **I-γ: fixed.** The in-memory one-holder rule now matches on tenant as well, and covers live links only. The comment explains why `deleted_at` does not apply.

## Tests run (private throwaway cluster, copies of the heads)

- **Identity `8bd35cb`:**
  - Suites: `organisation-accounts.http`, `email-messages`, `password-recovery`, `work-customer-create`, `organisation-roles.http`, `organisation-roles.review`, `row-level-security`, `native-sign-in`, `mfa-http`.
  - **110 passed**, plus the L-C / I-δ probe (copy only).
- **Work `c384c0d`:**
  - Full `pnpm test` (CI-style superuser DB): **52/52 tasks, 6,452 tests passed**.
  - `db:migrate` as a NOBYPASSRLS owner.
  - L-B populated and clean probes, plus the lock-visibility probe.
  - The L-A handler probe (copy only, deleted afterwards).

## Cleanup

- The private cluster, Redis and the scratchpad copies were deleted.
- Repositories are at `8bd35cb` and `c384c0d`, and clean.
