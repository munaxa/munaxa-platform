# Security review: Work grants by introspection, organisation role administration, MFA for sensitive Work permissions

Reviewer: independent application security review (did not write the code). Date: 2026-11-29.

## Scope and heads reviewed

| PR | Head reviewed | Checkout |
|---|---|---|
| munaxa/munaxa-identity#43 | `63ea36a3dec4670024b88c05a20ff2eeb5cf77da` (matches local HEAD) | /home/claude/munaxa-identity |
| munaxa/munaxa-work#67 | `675f37eca8f6ba196e9f85dce6af7ccf2bab04c7` for code; head then moved to `7e2fa11e46c141a249cedcd1942b04f3c8ac4dcf`. I confirmed that `675f37e..7e2fa11` changes only `docs/api/openapi.json` (+66 lines, which document the four role routes), so every finding below applies to `7e2fa11` | /home/claude/munaxa-work |
| munaxa/munaxa-platform#234 | `b58db85a5a23dffabc971fbf3074e72ee63980ba` (matches local HEAD) | /home/claude/munaxa-platform |

Nothing in any repository was modified, committed or pushed.

## Verdict

**There is one High finding and no Critical.** H-1 must be fixed before merge. The Medium findings
should be fixed before production use of the role administration API.

The core mechanics hold up, both on reading and in live probes:
- **Introspection:** it answers only about the token's own session, and fails closed.
- **Work grant cache:** it is keyed by token and checks sub/tid/sid.
- **Organisation scoping:** it holds under row-level security and the tenant filter.
- **Role prefix:** the `work-` prefix keeps Control roles out of reach.
- **Edge:** the no-Origin exemption cannot be reached through path tricks.
- **Work proxy:** it has no SSRF or redirect hole.

The weak points are policy, not mechanics:
- Identity's MFA check on role administration depends on configuration, while Work's does not.
- Nothing limits what a role administrator can grant, including to themselves.
- The MFA-sensitive set and the privileged-role list leave out real HR-sensitive data and one role that can administer members.
- Role changes can go unaudited.
- The rollout fails closed in ways that would take Work authorisation down if steps run out of order.

## Findings

### H-1 (High). Identity's role administration API requires MFA only when `MFA_POLICY` is not `off`, so Work's MFA gate on role administration can be bypassed by calling Identity directly

**Evidence**
- `munaxa-identity/apps/api/src/organisation/organisation-roles.service.ts:138` has
  `if (this.security.mfaPolicy.enforcing && !session.mfaSatisfied) return refuse('mfa-required');`.
  `enforcing` is `mode !== 'off'` (`apps/api/src/mfa/mfa-policy.ts:21-23`).
- `MFA_POLICY` defaults to `off` (`packages/config/src/environment.ts`, `oneOf(['off','privileged','all'], { default: 'off' })`).
- `munaxa-platform/infra/aws/stack/envs/prod.tfvars` sets no `identity_security_config`, so production Identity runs with `MFA_POLICY` off.
- Work treats `identity.membership.manage` as MFA-sensitive and refuses `off` in production (`munaxa-work/apps/api/src/identity/mfa-sensitive-permissions.ts:31-44`, `packages/config/src/environment.ts:211`). So the Work route says role administration needs a second factor. But the Identity routes are public: Identity is internet-facing, the routes need only a bearer token, and the edge exempts them from the Origin check.

**Exploit**
1. An attacker has an organisation administrator's password, and no second factor is required.
2. They sign in at Identity in their own browser and copy their own `__Host-mx_session` value. It is HttpOnly, but it is their own browser.
3. They call `PUT https://<identity>/api/auth/organisation/products/work/members/<self or accomplice>/roles/work-hr-admin` with `Authorization: Bearer <token>`.
4. Identity grants the role, because `enforcing` is false. Work's `work.mfa_required` on `/api/v1/identity/members/.../work-roles` is never involved.

The new role's MFA-sensitive grants stay withheld in Work. Everything outside Work's sensitive set becomes usable at once, and see M-1 for how much that is:
- disciplinary investigations and findings
- leave justifications (close to health data)
- recruitment offers
- letters that include salary
- addresses, emergency contacts, nationality and notes
- organisation-wide performance reviews
- bulk exports of employment, leave and attendance

**Fix**
- Make the MFA requirement on these routes unconditional: `if (!session.mfaSatisfied) return refuse('mfa-required')`. Do the same for the product administration grant whatever `MFA_POLICY` says. Do not tie it to whether sign-in enforcement is on.
- Alternatively, refuse to serve the organisation routes at all (404 or 503) when `MFA_POLICY=off` outside development.
- Add a step-up requirement too (see M-3).
- Add an integration test: with `MFA_POLICY=off`, an administrator without MFA is refused.

### M-1 (Medium). The MFA-sensitive permission set leaves out several kinds of HR-sensitive data

**Evidence:** `munaxa-work/apps/api/src/identity/mfa-sensitive-permissions.ts:20-44`. The rule covers compensation, payroll and document modules, the people identifiers, `people.export/import`, `read-sensitive` and identity `*.manage`. These are left out, each with its data:

| Permission(s) left out | What it reaches | Evidence |
|---|---|---|
| `letter.include-salary` | Issues letters that state a person's salary | `packages/modules/letters/src/application/letter-issue.use-case.ts:124` |
| `recruitment.offer.read`, `recruitment.offer.manage` | Offer terms, including proposed pay | `packages/modules/recruitment/src/domain/offer.ts` |
| `leave.read`, `leave.export` | Leave justifications, which the code itself calls "close to health data" | `packages/modules/leave/src/api/leave.dto.ts:34` |
| `relations.*` | Disciplinary violations, investigations, `investigation.read-findings`, `action.issue` | catalogue |
| `people.address.*`, `people.emergency-contact.*`, `people.nationality.*`, `people.note.*`, `people.person.merge`, `people.history.*` | Personal data | catalogue |
| `employment.export/import`, `attendance.export/import`, `onboarding.export`, `recruitment.export/import`, `organization.export/import` | Bulk exfiltration or bulk overwrite | catalogue |
| `workflow.definition.manage`, `workflow.group.manage` | Re-routing approval chains, including payroll and compensation approvals, to oneself | catalogue |
| `performance.review.read-all`, `performance.talent.*`, `performance.calibrate` | Performance and talent data | catalogue |

**Scenario:** someone with a stolen password, on any role or delegation that carries these permissions but is not MFA-privileged at Identity, reads them with no second factor. That includes a future custom role, `work-staging-*`, or any role reached through H-1. This breaks ADR-0081's own principle that sensitive permissions are withheld "whatever role conferred them".

**Fix**
- Add the permissions above, or adopt a deny-by-default rule: everything except `*-own`, `*:read-about-self`, team reads and profile/preference needs MFA for an HR product.
- Have the spec assert every `:export` and `:import` permission.
- Regenerate `WORK_PRIVILEGED_ROLES` from the same rule.

### M-2 (Medium). `work-staging-operator` can administer members but is not MFA-privileged, is seeded into every organisation, and is left out of the consistency test

**Evidence**
- `munaxa-identity/apps/api/scripts/work-roles.mjs:175-182`: `work-staging-operator` holds `...module_('identity')`, which includes `identity:membership:manage`, `user:manage`, `invitation:manage`, `delegation:manage` and `portal:manage`.
- `apps/api/scripts/seed-work-roles.mjs:88-89`: the staging roles are always seeded, production organisations included.
- `packages/config/src/work-roles.ts:22-34` and `munaxa-platform` `nonprod.tfvars` do not list it.
- `packages/testing/src/work-grant-transport.integration.test.ts:332` checks only `PRODUCTION` and the personas, not `staging`.

**Verified locally:** I created a throwaway account holding only `work-staging-operator`. It signed in with `mfa: false` and no prompt. Identity's organisation API then answered `AUTH_MFA_REQUIRED` while MFA was enforced. It lists as `requiresMfa: false` in `GET .../roles`, and any customer organisation administrator can assign it.

**Impact:** in MFA-enforcing deployments the role fails closed, so it is a usability gap there. Under H-1 it is a non-MFA administration role, and it is staging tooling sitting in customer catalogues.

**Fix**
- Stop seeding `work-staging-*` outside non-production, using the same guard as the Testing personas.
- Or add the role to `WORK_PRIVILEGED_ROLES` and the tfvars list.
- Extend the test to cover every role the seed script writes.

### M-3 (Medium). No limit on what an administrator can grant, no segregation-of-duties check, and no step-up re-authentication

**Evidence:** `organisation-roles.service.ts` `assign()` (around lines 183-210) accepts any role with the `work-` prefix for any active account in the organisation, including the caller.

**Verified locally:** an MFA-verified administrator self-assigned `work-testing-payroll-preparer`, `work-testing-payroll-approver` and `work-org-admin`. Introspection then returned `work:payroll:calculate`, `work:payroll:approve` and `work:payroll:finalize` together. In production the same applies to `work-payroll-admin` plus `work-payroll-approver`. The role catalogue's segregation-of-duties design ("nobody decides what they prepared") can be undone by one administrator in two calls.

MFA is checked only as "this session passed a factor at sign-in", which can be hours old. Identity's own operator `role-assign` refuses privileged roles altogether (`apps/api/src/ops/operator.ts:471-499`). The customer-facing path has no equivalent guard.

**Fix**
1. Refuse conflicting pairs at Identity, at minimum payroll or compensation preparer with approver, and preferably also self-assignment of any role the caller does not already hold.
2. Require a recent `/api/auth/reauthenticate` (for example within 5 minutes) for assigning a role in `MFA_PRIVILEGED_ROLES`.
3. Notify the organisation's other administrators of privileged grants.

### M-4 (Medium). Any service that sees a user's session token can administer Work roles as that user

**Evidence**
- Every Identity session token carries `aud: ["munaxa-work","munaxa-control"]`: `munaxa-platform/infra/aws/stack/services.tf:165`, and seen in local probes.
- The "aud gate" (`organisation-roles.service.ts:133`, `token-introspection.ts:176`) therefore accepts any session token, including one presented to Control.
- The ADR states that no product credential exists. The routes are public and need only a bearer token.

**Scenario:** each of these holds or can obtain user tokens:
- the Work API, which receives every user's token
- the Next portals, which read the cookie server-side
- Control's API
- any log or crash dump that captures an Authorization header

A compromise of any of them, or a bug that logs a header, is enough to replay an administrator's token against Identity and grant roles in that organisation.

**Fix**
- Require a product client credential on `/api/auth/organisation/*` as well as the user token. The OIDC client secret mechanism exists, or use mTLS, or limit the route to the private network or ALB-internal path.
- Over time, issue product-specific audiences or use token exchange, so a Control token cannot drive Work administration.

### M-5 (Medium). A role change can take effect without an audit record

**Evidence:** `organisation-roles.service.ts:195-206`. The flow is `roles.assign(...)`, then `fitsInCookie(...)`, which resolves grants from the database and signs a probe token, then `record(...)`.
- If `fitsInCookie` throws (database hiccup or signer error), the controller returns 503 `AUTH_UNAVAILABLE` and the role stays assigned, unaudited. A retry answers `changed: false` and still writes no audit.
- `record()` swallows audit failures with only a stderr line (line 297).
- The rollback `revoke` on overflow is not audited.
- Concurrent PUTs of the same role (embed mode) can roll back each other's assignment.
- Between assign and rollback the grant is live to introspection, and Work caches it for up to 5 s.

**Fix**
- Compute the projected permissions before writing. The resolver input is the current assignments plus the new role, so nothing needs to be written to measure it.
- Write the assignment and the audit event in one transaction, or through an outbox, and fail the request if the audit cannot be written.
- Audit refusals too (`forbidden`, `mfa-required`, `last-administrator`, `session-too-large`).

### M-6 (Medium). Rollout and production fail closed in ways that take Work down

**Evidence**
- The defaults are Identity `IDENTITY_TOKEN_PRODUCT_GRANTS=omit` and Work `PLATFORM_AUTH_TOKEN_GRANTS=refuse`. With those defaults, only the order "Work with `accept`, then Identity, then Work `refuse`" works (ADR-0009 line 68, ADR-0081 line 66).
- The Platform PR sets neither flag for nonprod. If the Identity image lands first, or Work ships with `refuse` before Identity, every Work user resolves zero grants.
- Work production requires MFA for sensitive permissions (`environment.ts:211`) while production Identity has `MFA_POLICY` off (prod.tfvars). Every pay, payroll, document and identifier feature is then refused to everyone in production until Identity's MFA is configured.
- `accept` has no production guard or expiry (`environment.ts:135`).

**Fix**
- Encode the rollout in the Platform PR: Work env `PLATFORM_AUTH_TOKEN_GRANTS=accept`, plus a follow-up PR that removes it.
- Block the production Work deploy until prod `identity_security_config` sets `mfa_policy=privileged`.
- Log a warning on every startup while `accept` is set, and make it refuse `NODE_ENV=production` after a date or behind an explicit acknowledgement variable.

### L-1 (Low). Shared per-address rate-limit budget for the role routes across all tenants

`munaxa-identity/apps/api/src/platform/security.ts:413-428`: only introspection is carved out of `api-per-ip` (300 per minute). Identity's edge never fills in `userId`, so `api-per-user` never applies.
- Every role-administration call from Work comes from Work's egress address. So does every other non-introspection Work-to-Identity call.
- Work has no rate limiting of its own.
- One tenant's administrator scripting the endpoint can push every tenant into 429 for a minute.

Fix: give the organisation routes their own limit keyed on the token's `sub`/`sid`, and add a per-membership throttle in Work.

### L-2 (Low). The last-administrator rule blocks only self-removal

`organisation-roles.service.ts:224`. Two administrators who each remove the other at the same time both succeed, leaving the organisation with no administrator and no way back except an operator. Fix: count the organisation's remaining holders of the administration grant, under a lock or a serialisable transaction, for every removal of an administration role.

### L-3 (Low). `accept` mode keeps stale token grants when Identity omits `grants`

`platform-token-authentication.ts` (`rawGrantsFor`, around line 183). In `accept` mode, an `active` answer without `grants` falls back to the token's `perms`, which are frozen until the token expires. A rolled-back Identity therefore silently brings back revocation-blind grants. Fix: as in M-6, plus a metric or alert whenever the fallback is used.

### L-4 (Low). Work and Identity disagree on membership status

`packages/modules/identity/src/application/member-platform-account.query.ts`. The query does not check that the Work membership is active, so roles can be given to the account behind an ended membership. Identity checks only its own account status. Today there is no access impact, because an inactive membership resolves no tenant. Fix: refuse inactive memberships in the query.

### L-5 (Low). Audit trail is split, and Work keeps none

Work keeps no audit record of proxied role changes. Identity's event has the actor's Identity id but not the Work tenant or membership. Fix: write a Work audit event that carries the correlation id passed to Identity.

### Info

- **I-1. Edge no-Origin exemption (`edge.middleware.ts:64-69`) is safe today.**
  - `canonicalRoute` decodes, resolves dot segments and lowercases before the prefix test, so `/api/auth/organisation/../login` and its encoded forms are not exempt.
  - The controller reads only `Authorization`. Probe: cookie only, no Origin, gave 401 `AUTH_UNAUTHENTICATED`.
  - The risk is a future route under the prefix that reads a cookie. Recommend enforcing the invariant: reject any request on these routes that carries the session cookie or a browser `Origin`/`Sec-Fetch-Site`, or add a test that lists every handler under the prefix.
- **I-2. Introspection disclosure is limited to the caller.** It answers only about the token's own session and only the `work:` namespace. Control's audience gets no grants (probe: `?grants=munaxa-control` returned no `grants` field). A non-string or array `grants` query answers nothing. When grants cannot be resolved it answers 503, never an empty set. Because of M-4, though, the aud gate gives no separation between products.
- **I-3. Work session cache (`session-revocation.ts`) is sound.**
  - The key is the SHA-256 of the full token, so two users cannot share an entry.
  - Answers are checked against sub/tid/sid.
  - A malformed `grants` value fails the whole answer.
  - A recorded negative always wins.
  - Removed grants persist for at most `cacheMs` (5 s) per token, as documented.
  - If Identity is down the request is refused (401), never served from the token.
- **I-4. Work proxy client (`work-roles.client.ts`) has no SSRF or redirect hole.** The base comes from configuration, it uses `redirect: 'error'`, the account id is `encodeURIComponent`'d, the role key is checked against `^work-[a-z0-9-]{1,59}$`, and every unknown answer becomes 503. One fragility: an introspection URL configured with a trailing slash resolves the base to `/api/auth/introspect/organisation/...` (`work-roles.client.ts:144`), and every call returns 503.
- **I-5. Tenant binding before calls is correct.** The membership is looked up under the tenant's filter. Another tenant's membership id gives 404 before Identity is asked (spec line 173). Identity then scopes again: an account id from another organisation gave `ACCOUNT_NOT_FOUND` in my probe.
- **I-6. The problem-details `code` pass-through (`problem-details.filter.ts:51`) is limited to codes Work defines.** Only `work-roles.client.ts` sets `code`, and the regex refuses upper-case codes such as Prisma `P2002`. One gap: 403s whose detail is not "Requires X." do not become `work.mfa_required`. That is a usability issue, not security.
- **I-7. Sign-in size refusal (`auth.service.ts`) is ordered correctly.** It runs before the refresh token is issued and revokes the session it created. The revocation reason `admin-revoked` is misleading in the audit trail. The operator `role-assign` falls back to `{900000, omit}` when no environment is passed, which under-measures an `embed` deployment.
- **I-8. Platform PR housekeeping.** `nonprod.tfvars:122` still says Testing `mfa_policy` "stays off", while the value is `privileged`. The tfvars list duplicates Identity's default by hand, so they can drift (see M-2). The H-5 consistency test re-implements Work's rule as a regex instead of reading Work's list.
- **I-9. Test coverage.** The negative tests that exist are good: cross-tenant, non-Work role, no MFA, last administrator, overflow, cookie ignored. These are missing:
  - `MFA_POLICY=off` (H-1)
  - self-assigning conflicting roles (M-3)
  - an exception between assign and audit (M-5)
  - concurrent removals (L-2)
  - staging roles (M-2)
  - a non-Work audience token on the organisation routes in a deployment where audiences differ

## Probes run (local stack, throwaway account only)

- Employee (`yousef`) and manager (`omar`):
  - Tokens carry `aud [munaxa-work, munaxa-control]`, 0 `perms`, about 600 bytes.
  - `introspect?grants=munaxa-work` returned 22 and 53 grants. `?grants=munaxa-control` returned no grants.
  - Identity role routes returned 403 `AUTH_FORBIDDEN`. Cookie only returned 401.
  - Work `/identity/work-roles` returned 403 `Requires identity.membership.manage.`
- Throwaway `probe-reviewer@nour-logistics.example`, created with `work-staging-operator`, sub `32c738b3-c5e3-4db7-9e5c-9e271f369acd`:
  - Signed in without MFA. Identity role routes returned `AUTH_MFA_REQUIRED`.
  - After TOTP enrolment and an MFA sign-in, listing roles worked.
  - `control-operator-admin` returned `ROLE_NOT_FOUND`. The other organisation's account returned `ACCOUNT_NOT_FOUND`. An encoded traversal in the account id returned `INVALID_REQUEST`.
  - Self-assigning payroll preparer, payroll approver and org-admin was allowed (M-3). I then removed all three.
  - Removing its own last administration role returned `LAST_ADMINISTRATOR`.
  - The account still exists in the local Identity database. The local TOTP secret and token files were deleted.
- Test suites:
  - Work `src/identity` and `src/tenancy`: 369 passed.
  - Identity `packages/config`: 101 passed.
  - Platform `test_task_guard.py`: OK.

## Not verified

- **Identity integration suites** (`packages/testing`, including the new organisation-roles and work-grant-transport suites): not run, because they truncate the shared PostgreSQL and would wipe the local walkthrough database.
- **Work MFA withholding end to end**: not run with a real MFA-verified administrator who has a Work membership. The probe account has no Work membership, so I relied on the Work specs.
- **`embed` mode**: the overflow rollback and its race were reviewed in code only.
- **Platform `terraform test`** (`stage-e-manifest.tftest.hcl`): not run, because terraform is not installed.
- **AWS**: neither the actual production configuration nor deployed images were inspected. The H-1 and M-6 production impact is inferred from `prod.tfvars` having no `identity_security_config`.
- **Running builds**: the local Identity `dist` was built at 21:26 and the Identity head commit is from 21:54, so the running build may predate the last commit by minutes. The code paths I probed match the source I reviewed.

---

## Addendum 1 (re-review, 2026-11-30)

### Heads re-reviewed

| PR | Head | Base | Commits since the first review |
|---|---|---|---|
| munaxa-identity#43 | `5ac656e` (matches local HEAD and origin) | `4ba5568` | `e5d1f43`, `5ac656e` |
| munaxa-work#67 | `a6ab289` (matches local HEAD and origin; merge-base `c37ea81`) | `c37ea81` | `e40d552`, `a6ab289` (and the two rebased earlier commits) |
| munaxa-platform#234 | `2e9ecb2` (matches local HEAD and origin; merge-base `f82624e`) | `f82624e` | `97be885`, `2e9ecb2` |

Nothing in the repositories was changed. All three working trees are clean.

### What was run

**Live stack: no probes.** The new code is not deployed there: its dist is the older build, and I did not rebuild or restart it.

**Identity integration suites**, run against a separate throwaway database, not the walkthrough database:
- Setup: `identity_review_tmp` on the local cluster, Redis db 9.
- Suites: `organisation-roles.review`, `organisation-roles.http`, `work-grant-transport`.
- Result: 3 files, 36 tests, all passed.
- Cleanup: the database was dropped and Redis db 9 flushed afterwards. The walkthrough `identity` database was not touched (6 accounts, as before).

**Unit and configuration tests:**

| Suite | Result |
|---|---|
| Identity `organisation-gate.test.ts` | 7 passed |
| Identity `packages/config` | 104 passed |
| Work `src/identity` and `src/tenancy` | 387 passed |
| Work `packages/config` | 108 passed |
| Platform `test_task_guard.py` | OK |

**Drift and header checks:**
- Work's emitter (`emit-permission-catalogue.mjs --mfa-sensitive`, and without the flag) produces exactly Identity's committed `artifacts/work-mfa-sensitive-permissions.json` (83 grants) and `work-permissions.json`.
- Node's `fetch` (undici) sends `sec-fetch-mode: cors` but no `Origin` and no `Sec-Fetch-Site`. So Work's server-side calls pass Identity's new browser-refusal gate, and a gate on `Sec-Fetch-Site` does not refuse legitimate server calls.

### Status of the original findings

| ID | Status | Evidence and residual |
|---|---|---|
| H-1 | **Fixed** | `organisation-roles.service.ts` `administrator()`: `if (!session.mfaSatisfied)` is now unconditional and the refusal is audited. Regression test: `work-grant-transport.integration.test.ts:703` (MFA_POLICY=off, still refused). prod.tfvars now sets `mfa_policy = "privileged"`. |
| M-1 | **Fixed** | Work's rule (`mfa-sensitive-permissions.ts`) is now: every `.export`/`.import`; all of compensation, payroll, document and relations except three configuration reads; people except person read/manage, tag, capability and preference; and `leave.read`, `leave.approve`, `letter.include-salary`, `recruitment.offer.*`, `workflow.definition/group.manage`, `performance.review.read-all`, `performance.talent.*`, `performance.calibrate` and identity `*.manage`. I checked each item from the first review against the generated list. The `-own`, `-about-self` and `-team` reads are exempt, which leaves residual N-6. |
| M-2 | **Fixed** | `seed-work-roles.mjs`: staging roles are seeded only with `--staging-roles`, behind the same non-production guard as the personas. `work-staging-operator` and `work-staging-recruiter` are in `WORK_PRIVILEGED_ROLES` and in the nonprod tfvars. The consistency test now covers staging roles (`work-grant-transport.integration.test.ts:310-330`). Rows already seeded in existing non-production organisations remain, and are now privileged. |
| M-3 | **Fixed, with residual** | The service now refuses three things: self-assignment (`SELF_ASSIGNMENT`); pay preparation together with pay decision on one account (`role-administration-policy.ts`, `SEGREGATION_OF_DUTIES`); and a privileged role without a step-up within `MFA_REAUTH_WINDOW` (default 5 min, bounded 1 to 15 min). A sign-in inside the window counts as the step-up. Refresh keeps the session's `createdAt`, so the window cannot be re-armed by refreshing. Reauthentication needs both password and factor when the account is enrolled. Tests: review suite lines 169-208. Residual: N-5. |
| M-4 | **Fixed in design, off until configured** | Identity's `gateOf` (`organisation-roles.controller.ts`) requires `x-munaxa-product-credential`. The comparison uses SHA-256 digests with `timingSafeEqual`, so length does not leak. Production refuses to start with the API enabled and no credential, because `MUNAXA_ENV` is derived from `NODE_ENV`, which also covers Testing. Work sends the credential (`work-roles.client.ts` `headersFor`). Both Platform environments set `identity_organisation_api = "disabled"` until the owner creates the secret. Residuals: the Work API itself still holds every user's token and the credential, which is inherent; and N-1 (rotation). |
| M-5 | **Fixed** | Each change runs in one `prisma.unitOfWork`, which `withTenant` joins through async-local storage: the role ports, the directory, the resolver reads, the advisory lock (`pg_advisory_xact_lock(hashtext('identity.role-administration:<tenant>'))`) and `PrismaAuditRepository.appendChained`. The checks re-run under the lock. The cookie measurement reads the uncommitted write. A refusal after the write (`session-too-large`) is thrown, so it rolls back. An audit failure rolls back the change. Refusals are audited best effort. Tests: review suite lines 224-237. Residuals: N-7 and N-8. |
| M-6 | **Fixed** | Platform's `work-grant-transport.tf` sets nonprod to `embed` + `accept` with `work_token_grants_until = "2027-01-31"`. Validations require a date with `accept` and refuse `embed` with `refuse`. Work refuses `accept` in production without a last day, or after it (`grant-source.ts`), and warns at startup and at most once a minute on each fallback. prod.tfvars uses the defaults (omit/refuse) and `mfa_policy = "privileged"` with the production roles. The MFA key ring still has to be written before `services_enabled`, as documented. Residual: N-2. |
| L-1 | **Mostly fixed** | Identity: `organisation-per-user` is 120/min per account, checked once the token resolves. The routes are carved out of `api-per-ip` into `organisation-per-ip` at 3,000/min. Work: 60/min per tenant and actor. Residual: N-3. |
| L-2 | **Fixed** | `lastAdministrator()` counts every active, unscoped, unexpired holder of any role that grants administration, under the organisation lock, for every removal by anyone. The concurrent removal test passes (review suite line 291). |
| L-3 | **Fixed** | `accept` needs a last day in production, warns on every start, and reports each fallback (`tokenGrantReporter`). |
| L-4 | **Fixed** | `member-platform-account.query.ts` returns `active`. Work refuses to give a role to an inactive membership (`work.member_not_active`); taking one away is still allowed. |
| L-5 | **Fixed** | Work logs `work.role_administration` (tenant, actor membership, target membership, role, outcome, correlation id) and forwards the correlation id to Identity's audit. Identity audits refusals (`authz.policy.denied`). |
| I-1 | **Fixed** | `gateOf` refuses a request carrying the session cookie, `Origin` or `Sec-Fetch-Site` (`BROWSER_REQUEST_REFUSED`) before the token is read. |
| I-2 | **Addressed** | The aud gate now sits behind the product credential. Test: review suite line 312, a token for another audience administers nothing. |
| I-3 | Unchanged, sound | |
| I-4 | **Fixed** | `workRolesBaseFrom` strips trailing slashes, query and hash. |
| I-5 | Unchanged, sound | |
| I-6 | Unchanged, sound | The new codes are mapped explicitly. |
| I-7 | **Fixed** | The revocation reason is now `session-too-large`. `role-assign` refuses to run without the service environment. |
| I-8 | **Fixed** | The nonprod.tfvars comment is corrected. The privileged lists are checked by `test_task_guard.py`. |
| I-9 | **Fixed** | New negative tests for H-1, M-3 (self, separation of duties, step-up), M-5 (audit failure, measurement failure), L-2 (concurrent removal) and the other-audience token. |

### New observations (no Critical, High or Medium)

- **N-1 (Low). The product credential cannot be rotated without an outage.**
  - Identity accepts exactly one value (`IDENTITY_PRODUCT_CREDENTIAL_WORK`).
  - Rotating it needs Identity and Work to switch at the same moment, or role administration answers 503 in between.
  - A leak with no rotation path tends to be left in place.
  - Fix: accept a list of current and next values, compare each in constant time, and log which one matched by its index.
- **N-2 (Low). The `accept` expiry is checked only at process start.**
  - A long-running Work task keeps reading token grants after 2027-01-31, until it restarts.
  - From that day, any restart (deploy, scale-out, crash) refuses to start, failing closed. A forgotten follow-up becomes a Testing outage at an arbitrary moment.
  - Also, any future date is accepted, so `9999-12-31` passes.
  - Fix: re-check the date per request, or hourly, and fall back to `refuse` rather than exiting; cap the window, for example at 90 days from the build date.
- **N-3 (Low). Role administration still has budgets shared across tenants and Work tasks.**
  - Identity's `organisation-per-ip` (3,000/min) is shared by every Work task and every tenant: 25 administrators at the 120/min per-account cap exhaust it.
  - Work's 60/min limiter is in memory per task, so the effective per-person limit grows with the number of tasks.
  - This is far better than before. Consider keying the edge rule on the product credential plus the tenant, and moving Work's limiter to Redis.
- **N-4 (Info). Correlation ids on Identity's audit can come from the client.**
  - Work forwards its request correlation id, which may come from the client's `x-correlation-id` header. The format is checked (`^[A-Za-z0-9._:@-]{1,128}$`).
  - So an administrator can choose the correlation id on Identity's audit records, and reuse one to make unrelated events look joined.
  - Prefer a Work-minted id, keeping the client's in a separate field.
- **N-5 (Low). Self-assignment and segregation-of-duties refusals have known gaps.**
  - An administrator who controls a second account in the organisation, or colludes with another administrator, can still give themselves any role by proxy: A gives C `work-org-admin`, then C gives A the role.
  - Separation of duties covers pay only. The role design's other decision pairs are not enforced at Identity: leave, letters, offers, requisitions, establishment, workflow approvals.
  - Scoped assignments are ignored by the check.
  - No other administrator is notified of a privileged grant.
  - Recommend notifying the organisation's other administrators of privileged grants, and extending the policy table over `OTHER_DECISIONS`.
- **N-6 (Low). Team-scoped reads still work on a password alone.**
  - `leave.read-team` and `performance.review.read-team` are exempt (`SELF_OR_TEAM`).
  - So a manager's password alone reads their team's leave justifications, which the code itself calls close to health data, and their team's performance reviews.
  - This is a defensible product decision. Record it in ADR-0081, or redact `justification` for team reads without MFA.
- **N-7 (Info). Audit mirrors are written before the commit.**
  - Audit sinks (SIEM mirrors) receive the record inside the role transaction, before it commits.
  - A commit failure after the audit write (rare) leaves a mirror showing a change that never happened.
  - No sink is configured today as far as I saw; this matters only once one is.
- **N-8 (Info). The audit adapter's declared contract does not match what it does.**
  - `PrismaAuditRepository` declares `joinsTransactions = false` but in practice joins the role transaction through `withTenant`'s ambient store.
  - M-5 depends on that implicit behaviour. The review tests would catch a regression (audit failure means no change), but the declaration should say what the code does.
- **N-9 (Low). Drift between Work's rule and Identity's copy is not caught automatically.**
  - Identity's `check-catalogue-drift.mjs` checks only that the copied MFA-sensitive list names declared grants.
  - If Work's rule changes, that is detected only when someone runs `pnpm catalogue:refresh --from <work checkout>`. Identity's tests (`WORK_PRIVILEGED_ROLES` against the artifact) then fail as intended.
  - It is in sync today, as verified above. A scheduled job in either repository that compares both, or a published artifact, would close the gap.

### Not verified in this re-review

- **New Identity code on a running instance.** No live probe: the local stack runs the older build. Coverage comes from the integration suites on a throwaway database.
- **Platform `terraform test`.** Not run, because terraform is not installed.
- **Real AWS state.** Not checked: secrets, task definitions, whether the production MFA key ring exists.
- **Work admin screen handling of the new codes.** I did not check how the screen handles `work.reauthentication_required` and `work.role_administration_unavailable`, for example whether it sends the administrator to `/api/auth/reauthenticate`. The new commits do not change the screen.

### Verdict after Addendum 1

**No Critical, High or Medium finding remains open.** H-1 and every Medium (M-1 to M-6) are fixed as claimed, and the relevant tests pass. M-4's protection takes effect only once the owner creates the product credential and enables the API, which is intentional: the API is disabled until then. Nine new observations remain, all Low or Info (N-1 to N-9). None of them blocks merge.
