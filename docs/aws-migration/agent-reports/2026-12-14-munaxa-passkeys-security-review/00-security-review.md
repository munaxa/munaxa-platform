# Independent security review: passkey sign-in in Munaxa Identity (ADR-0018)

**Date** 14 Dec 2026 · **Scope** [munaxa-identity#79](https://github.com/munaxa/munaxa-identity/pull/79),
branch `claude/project-thread-48ou4d`, commits `0df247c` (passkeys) and `86b37dd` (related web
origins) · **Reviewer** independent Claude thread "Review passkey sign-in security" · **Method**
read-only code review of the whole diff (37 files, +4.5k lines) and of the code paths it touches
(AuthService, MFA flow, password recovery, two-admin two-step reset, sign-in block, edge limits,
ALB routes in munaxa-platform `infra/aws/stack`). Nothing deployed, no AWS call, the PR is not
merged by the reviewer. Work and School passkey PRs will be reviewed as an addendum.

Owner rules being implemented (Tamer, 14 Dec): (1) a passkey counts as two-step, also for Control
staff; (2) a per-company password rule: everyone keeps the password (default) / admins and HR with
a passkey must use it / everyone with a passkey must use it; (3) lost phone with passwords off: the
HR/admin setup code adds a new passkey and never brings the password back, an emailed reset is
refused; (4) "Add a passkey" offered once after a password sign-in ("Not now" = 30 days).

## Result

**0 Critical, 0 High, 1 Medium, 4 Low, 6 Info.** The core ceremony is sound. The Medium is about
a passkey surviving a password reset with nobody told.

| Id | Severity | Finding | Status |
| -- | -------- | ------- | ------ |
| M-1 | Medium | A new passkey is a complete sign-in credential (and counts as two-step), but adding one sends no notice, and a password reset or change does not remove it | Sent to builder |
| L-1 | Low | Setup-code window lets the password sign in any number of times for 30 min (ADR says once), and lets any reset token, e.g. an emailed link, set a password in that window | Sent to builder |
| L-2 | Low | Removing a passkey (lost or stolen phone) ends no session; app sessions stay signed in until Sign out | Sent to builder |
| L-3 | Low | Every ceremony accepts every configured origin (Identity, related web origins, every Android key hash) | Sent to builder |
| L-4 | Low | With related origins, script on a product host (work.munaxa.com is shared with Work admin, /me, /team) can run a passkey sign-in and then add a passkey, because a fresh passkey session counts as a recent sign-in | Sent to builder |
| I-1..I-6 | Info | See below | Noted |

## What holds [V]

- **User verification is required** in both ceremonies (`userVerification: 'required'` in the
  options, `requireUserVerification: true` in both verify calls). Discoverable credentials, no
  attestation (owner: any password manager).
- **Challenges are random, single use and bound.** 32-byte handle, only its SHA-256 is the cache
  key, 5-minute life; `take` deletes before use and only the caller whose delete succeeded goes on;
  the record must match purpose and client (`web` or the native client id); a registration challenge
  must match tenant, user and session. On the web the sign-in handle is in a `__Host-`, HttpOnly,
  SameSite=Strict cookie, so another site cannot sign a victim into the attacker's account (no
  login CSRF). The registration handle only comes back in a JSON answer a cross-site page cannot
  read.
- **RP ID and origin.** RP ID = Identity's host (or a configured parent, checked at start-up);
  expected origins = Identity's origin, configured related origins (https only in production,
  exact origins) and `android:apk-key-hash:` of configured signing keys. `/.well-known/assetlinks.json`
  and `/.well-known/webauthn` are served outside the `api` prefix; the ALB sends every path on the
  Identity host to Identity (priority 40), so both are reachable.
- **Counter / clone.** The library refuses a non-increasing non-zero counter; `recordUse` updates
  only if the counter read is still the stored one, so two parallel uses of one value cannot both
  pass. Synced passkeys (counter 0) are not counted, as expected.
- **userHandle** must equal the stored account id when present.
- **No account enumeration.** Unknown passkey, bad signature, counter and UV failures all answer
  the same (`passkey-invalid` / `AUTH_PASSKEY_REFUSED` / `invalid_passkey`). Credential ids are
  random and never listed to strangers (sign-in uses an empty allow list).
- **Directory table.** `identity_passkey_directory` has no grant to the runtime role, FORCE RLS
  gated by a GUC only the security-definer functions set, kept by a trigger; the credential id is
  globally unique (primary key), so one id can never name two accounts; `identity_passkey_owner`
  validates the id shape and returns only active organisations. `identity_passkey` and
  `identity_organisation_sign_in` carry the usual tenant RLS; an update cannot move a passkey.
- **Cross-organisation.** Sign-in only reaches the home account's own active memberships; a named
  organisation that is not one of them is refused. A blocked ("End sign-in") or disabled account
  or membership is refused (status checks on home and member).
- **Two-step (rule 1).** Passkey sessions get `mfaSatisfied` and `amr: ['passkey']`; Control
  checks the `mfa` claim (`authentication.guard.ts`), Work `mfa-sensitive-permissions` the same, so
  passkeys work there as owner asked.
- **Password rule (rule 2).** Checked only after the right password, on every path that can make a
  session from a password: direct sign-in (before any second-factor challenge), linked membership
  and only-organisation (`continueAs`), the organisation choice, and switching organisation from a
  password session. People without a passkey are never refused. Native sign-in maps it to
  `passkey_required`. The last passkey cannot be removed while any organisation covers the person.
  Changing the rule needs the product administrator with a two-step session or a recent
  confirmation, and is audited.
- **Lost phone (rule 3).** Email reset refused (`AUTH_PASSKEY_REQUIRED`) for a covered person
  outside the setup-code window; setup codes still refused for admins/HR (M-1 of 2 Dec); the
  two-admin reset now also works for passkey-only people, removes all passkeys and ends sessions
  (`lockdown.suspectedCompromise`) in one transaction.
- **Adding/removing** needs a recent sign-in or confirmation (`MFA_REAUTH_WINDOW`) on web and app,
  limited per session on the MFA budget, behind the edge origin check; at most 20 passkeys per
  person, serialised by a row lock. Names are escaped in the page; the page script is hash-pinned
  in the CSP.
- **Rate limits.** Sign-in routes on the sign-in budget per address; native routes JSON only.

## Findings

### M-1 Medium: a passkey survives a password reset, and nobody is told it was added

A passkey signs in on its own and counts as two-step. Anyone who has the password and a fresh
session (a customer person with two-step off, which is the default since 1 Dec) can add their own
passkey. When the real person later notices and resets or changes their password, every session
ends (existing behaviour), but the attacker's passkey stays and keeps signing in, as two-step.
Only the two-admin two-step reset removes passkeys. Identity already emails a notice for a password
change and for a two-step reset (`delivery/messages.ts`), but not for a new passkey.

**Fix [R]:** email "A passkey was added to your Munaxa account" on every add (web and app), with
the same "This was not me" path, telling the person to remove it on the passkeys page or ask their
administrator. **Owner call [O]:** whether a password reset by email link should also remove the
person's passkeys (covered people cannot reset by email anyway).

### L-1 Low: the setup-code window is wider than the rule

`openSetupGrace` keeps the window open for 30 minutes; within it the password signs in any number
of times (ADR-0018 says "once"), and `passwordMaySet` lets any reset token set a password, so an
emailed link also works in the window. **Fix [R]:** only the reset token the setup code issued may
set the password during the window; make the ADR match (or close the window at the first password
sign-in).

### L-2 Low: removing a passkey ends no session

After a phone is lost or stolen, the person removes its passkey, but that phone's app session (which
stays signed in until Sign out, owner 13 Dec) keeps working. Adding a TOTP factor already ends other
sessions. **Fix [R]:** on removal, end the person's other sessions (or offer it on the same pop-up).

### L-3 Low: every ceremony accepts every origin

Web routes accept Android key hashes and native routes accept web origins. Not exploitable on its
own (an origin is attested by the browser or Credential Manager), but narrower is safer. **Fix [R]:**
web routes accept web origins only; native routes accept only the calling client's own key hash.

### L-4 Low: passkey management on related origins

`86b37dd` lets Identity pages served on product hosts (`work.munaxa.com/api/auth/*`, operator host)
use passkeys. work.munaxa.com is the same origin as Work admin and the /me and /team portals, so a
script bug there could start a passkey sign-in (the person still has to approve the prompt), and the
new session then counts as recent, so it could add a passkey of its own (no attestation is asked, so
a made-up key is accepted). Together with M-1 this is a persistent credential. **Fix [R]:** serve
passkey registration and removal (web) only on Identity's own host; sign-in may stay on related
origins.

### Info

- **I-1 Tests to add:** counter going backwards, UV flag false, email reset refused for a covered
  person, two-admin reset removing passkeys, organisation switch refused, stale session refused when
  adding.
- **I-2** `@munaxa/auth` `providers.ts` `assertsMfa` does not know `passkey`; no product uses it for
  Identity tokens today (Control/Work read `mfa`), and it fails closed.
- **I-3** Any product's administrator sets the organisation-wide rule (a Docs admin can change it for
  Work HR). By design; documented.
- **I-4** "Confirm it's you" still takes the password for covered people (documented in ADR-0018).
- **I-5** Synced passkeys count as two-step for Control staff; their strength is the person's
  Apple/Google account (owner rule 1, accepted).
- **I-6** An organisation with one administrator who is covered and loses every passkey has no
  second administrator for the reset; operator CLI only, same as TOTP today.

## Next

Builder fixes M-1 and L-1..L-4 on the same branch; reviewer re-checks and adds `01-re-review.md`.
Work and School passkey PRs: addendum in this folder.
