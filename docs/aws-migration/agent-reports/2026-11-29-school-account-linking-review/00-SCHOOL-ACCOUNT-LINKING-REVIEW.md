# Independent security review: School account linking and staff invitations (29 Nov 2026)

Read-only review, repository code only. Nothing was changed in the two PRs, nothing was merged by
this review, and nothing in AWS was read or changed.

| PR | Head reviewed | What it does |
| --- | --- | --- |
| munaxa-identity#38 | `01cbec6` | `POST /api/auth/oidc/accounts`: an OIDC client (client id + secret) creates a Munaxa account in the organisation it is bound to and emails a "choose your password" link. Off unless `IDENTITY_OIDC_ACCOUNT_INVITES=enabled`. |
| munaxa-school#36 | `4302e78` | "Give app access" routes that connect a School login to a parent, student or employee record (C-1); staff of a Munaxa-sign-in school are invited through Identity instead of getting a School password (C-2); an untouched temporary School password is discarded at the first Munaxa sign-in. |

## Verdict

**No Critical and no High finding.** One Medium, four Low, two Info. The Medium is conditional on
configuration (invitations are off by default) and does not block merging; it must be settled
before `IDENTITY_OIDC_ACCOUNT_INVITES` is turned on in Testing.

| Id | Severity | PR | Title |
| --- | --- | --- | --- |
| M-1 | Medium | identity#38 | Invitations reach the whole organisation a client is bound to; in Testing the demo school shares `munaxa-group` with Docs, so a school administrator can mint verified accounts that Docs JIT-provisions |
| L-1 | Low | identity#38 | "Unchecked local account" is treated as unused: an operator-made account in use but never marked checked gets a password-setting link |
| L-2 | Low | identity#38 + school#36 | No per-recipient throttle on invitations; resends spend the School server's shared Identity budget |
| L-3 | Low | school#36 | School "Forgot password" still issues School temporary passwords to Munaxa-only staff |
| L-4 | Low | school#36 | Automatic linking trusts record emails that roles without `user:manage` can set |
| I-1 | Info | identity#38 | `exists` / `disabled` answers plus `sub` let a client enumerate accounts in its organisation |
| I-2 | Info | identity#38 | Federated create path has no unique-violation handling (concurrent invites give a 500) |

## What was checked and holds

### Identity endpoint (identity#38)

- **Organisation comes only from configuration.** `invite` takes the organisation from the
  authenticated client (`client.organisation`, `IDENTITY_OIDC_CLIENTS`), never from the request
  (`oidc-accounts.service.ts` lines 82-96). The existing-account lookup and both creates run in
  `withTenant(tenantId)` and filter on that `tenantId` (line 105). Test "creates only in the
  client's own organisation" covers it.
- **Client authentication is the token endpoint's own.** `authenticateClient` was extracted from
  `token` unchanged (basic or post, never both, never neither), so both routes refuse the same
  requests. Test "refuses a wrong secret, an unknown client and no credentials, and creates
  nothing".
- **No takeover through an existing account.** An existing account is never changed: a checked or
  password-less one answers `exists`, a federated one `company-sign-in`, a disabled one `disabled`
  (lines 117-122). The only side effect on an existing account is a new link for an unchecked
  local one (see L-1), and that link is delivered by Platform's `PasswordResetService` to the
  **stored** `account.identifier` (`packages/platform/auth/src/reset.ts` line 122), not to the
  address in the request. Only the mailbox owner can use it.
- **Email case-folding is consistent.** The endpoint normalises with `trim().toLowerCase()`, the
  same function as `PrismaUserDirectory.findByIdentifier`, `sso-operator.ts` and the edge limits,
  so the same address cannot become two accounts in one organisation by letter case. Non-ASCII
  addresses pass the shape check; because delivery always goes to the stored identifier, a
  Unicode lookalike can at worst create a separate account whose link goes to the lookalike
  mailbox, not take over an existing one.
- **Company sign-in domains.** An address on a domain owned by another organisation's enabled
  connection is refused (409). On this organisation's own domain a password-less federated
  account is made, exactly as the operator's `sso-account-create`.
- **The temporary password is unusable.** A new local account gets the hash of 48 random bytes
  (`randomBytes(48)`, line 175), generated and hashed in memory, never logged, returned or stored
  elsewhere. Nobody can sign in until the emailed link sets a password; using the link also marks
  the address checked (`password-recovery.ts` line 339-340) and revokes sessions. A link whose
  email did not leave is revoked at once.
- **No role is granted** by the endpoint.
- **Edge.** The route is server to server (no Origin check, like the token route) and is counted by
  the `sso-per-ip` rule (300 per 5 minutes per address). It is 404 unless both the provider and
  invitations are enabled; startup refuses invitations without the provider or password recovery.

### School (school#36)

- **Permissions.** Every new route is on `UsersController`, which is class-gated by `user:manage`
  (SchoolAdmin). Granting roles through `grantEmployee` uses tenant role ids only and is no wider
  than the existing `PUT /users/:id/roles`, which already lets `user:manage` set any tenant role.
- **Tenant isolation.** Records and accounts are looked up with `tenantId` and run under RLS
  (`TenantRepository.run`). The Identity invitation uses the school's own client
  (`clientFor(tenant.slug)`), so Identity's organisation boundary applies.
- **Linking rules.** A record already connected is refused (409), an account already connected to
  another record of the same kind is refused, two School accounts with one address are refused,
  and automatic linking only connects when exactly one unconnected record matches. A teacher
  facet is connected only when no other teacher record uses the account.
- **Discarding the temporary password.** On a Munaxa sign-in of an account with
  `mustChangePassword`, School sets `passwordHash`, `passwordResetIssuedAt` and
  `passwordResetExpiresAt` to null (`auth.service.ts` line 309). `login` refuses an account with no
  hash before any comparison, so the discarded password cannot be used. The sign-in that does
  this is already proved by Identity (verified email, subject binding, MFA for privileged roles).
  Staff created by #36 in a Munaxa-sign-in school never get a School password at all.

## Findings

### M-1 Medium: invitations reach the whole organisation, which Testing shares between products

**Where:** identity#38 `oidc-accounts.service.ts` (organisation from `client.organisation`);
Testing configuration `infra/aws/stack/envs/nonprod.stage-e-tasks.json`
(`school-munaxa-demo|munaxa-group|...`); munaxa-docs `federation.service.ts` (JIT) and
`prisma/schema.prisma` (`jitProvisioning @default(true)`).

Identity isolates invitations by organisation correctly, but an organisation is not the same thing
as one product's customer. In Testing the School demo client is bound to `munaxa-group`, the same
organisation as the Docs client (`docs-munaxa-group`) and the Munaxa operator accounts.

**Scenario:** anyone holding `user:manage` in the demo school (a school administrator) creates a
staff user with an address they control. School asks Identity to invite it; Identity creates a
local account in `munaxa-group` and emails the link to that address. The administrator sets the
password, which marks the address checked. A Docs tenant that signs in with Munaxa Identity for
`munaxa-group` with JIT on (the column default is `true`) now creates a Docs user for that account
at first sign-in, with the provider's default roles. Before #38 only an operator could create
accounts in `munaxa-group`; after it, every school bound to that organisation can.

In production, where each customer has its own organisation, this narrows to "a customer's School
administrator can add people that the same customer's Docs will JIT-provision", which is a
product decision rather than a vulnerability. It becomes cross-customer or cross-operator only
when one organisation is shared, as in Testing today.

**Fix (before invitations are enabled anywhere):**
1. Make invitations an explicit per-client permission (for example
   `IDENTITY_OIDC_INVITE_CLIENTS=school-acme,...`), so enabling the feature does not hand it to
   every configured client.
2. Refuse invitations for a client whose organisation is also used by another configured client
   or is the operator organisation, unless the operator overrides it explicitly.
3. For Testing, bind the demo school to its own organisation before turning invitations on, or
   keep them off.

### L-1 Low: an operator-made account in use but never marked checked is re-invited

**Where:** identity#38 `oidc-accounts.service.ts` lines 117-131.

The re-invite rule assumes an unchecked local account "was this route or an operator that made
it, and nobody has used it yet". An account the operator made with a password that the person is
already using, but for which `account-email-verified` was never run, is also unchecked. A client
can then have a password-setting link sent to it; using the link resets the password and revokes
sessions. The link goes only to the stored address, so this is not a takeover, but it lets a
School administrator push password-reset mail at other people in the organisation and the stated
guarantee is wrong.

**Fix:** re-invite only accounts this route made (`createdBy` starts with `oidc-client:`) that
have never signed in or set a password (`passwordUpdatedAt` null); answer `exists` otherwise.

### L-2 Low: no per-recipient throttle on invitations

**Where:** identity#38 `PasswordRecovery.invite` (no limiter call, unlike `request`, which limits
per organisation + identifier); `sso-per-ip` edge rule; school#36
`POST /users/:id/munaxa-invitation`.

`invite` bypasses the per-identifier limiter that "Forgot your password" uses, and School has no
resend throttle. A `user:manage` holder can resend one person's invitation repeatedly, up to the
`sso-per-ip` budget (300 per 5 minutes). That budget is per address and is shared with School's
own token exchanges, so all schools served by one School API share it: a burst of resends can
also delay Munaxa sign-in for every school on that deployment for up to five minutes.

**Fix:** in Identity, charge `invite` to the same per-identifier limiter (or its own, for example
3 per 15 minutes per organisation + address) and give the accounts route its own edge rule
instead of the sign-in budget; in School, refuse a resend within a few minutes of the last one.

### L-3 Low: School "Forgot password" still issues School passwords to Munaxa-only staff

**Where:** school#36 `auth.service.ts` `requestPasswordReset` (line 494), unchanged by #36.

A staff member of a Munaxa-sign-in school has no School password after #36, but anyone can still
ask School's "Forgot password" for their address and School emails a new temporary School
password (to the account's own address). It is refused at sign-in while
`STAFF_PASSWORD_SIGN_IN=disabled`, and the next Munaxa sign-in discards it again, so it is not
usable in production today. It does become usable in `enabled` mode (the non-production default)
and for school administrators in `emergency` mode, which recreates the password the PR set out to
remove.

**Fix:** when the account does not use a School password (`usesSchoolPassword` false) and the mode
is not `enabled`, do nothing (same 202) and point staff to Munaxa's own reset.

### L-4 Low: automatic linking trusts record emails set by other roles

**Where:** school#36 `app-access.links.ts` lines 27 and 40.

When an administrator creates a School user, it is connected to the single unconnected parent
record with that `email`, or employee record with that `personalEmail`. Those fields are written
by `parent:manage` (registrar) and `employee:manage` (HR), which do not need `user:manage`. A
holder of one of them could point an unconnected record at the address of an account about to be
created and so decide which person's record (HR self-service data, a teacher's classes, a
parent's children) the new login opens. The create response lists what was `linked`, so an
attentive administrator sees it, and the explicit "Give app access" buttons are not affected.

**Fix:** show the proposed links in the "New user" form for the administrator to confirm, or
link automatically only for records created after the account.

### I-1 Info: account enumeration inside the organisation

The endpoint answers `exists`, `disabled` or `company-sign-in` with the account's `sub` for any
address in the client's organisation. A client is trusted with its organisation, but School only
needs the result, not `sub`. Consider dropping `sub` from those answers (School #36 does not use
it).

### I-2 Info: concurrent invitations on a company domain

The federated create path has no `P2002` handling (the local path returns `409 try_again`), so two
simultaneous invitations for one company address give one 500. Cosmetic.

## Not covered

- Runtime testing: no services were run; the review is code reading plus the PRs' own tests.
- The admin web components (`app-access.tsx`, users page) were read only for what they send.
- Whether any Docs tenant in Testing has the Munaxa Identity provider with JIT on was not checked
  (that is AWS / database state); M-1's fix does not depend on it.
