# Passkey sign-in for Munaxa (14 Dec 2026)

**Owner request:** passkeys for Munaxa sign-in on iPhone and Android, with the password still possible
("Ok build that"). **Owner decision (card):** "Yes, all four rules".

## The four rules (as built)

1. A passkey counts as two-step sign-in (`acr=mfa`), also for Munaxa staff on Control.
2. A company setting with three levels: everyone keeps their password (default) / admins and HR sign
   in with a passkey only / everyone who has a passkey signs in with it only. Under the last two, a
   correct password from a covered person is refused with a note that says to use the passkey.
   Nobody without a passkey is ever covered.
3. Lost phone when the password is off: the HR or admin one-time setup code lets the person add a
   passkey on the new phone (a 30-minute window bound to that code). It does not bring the password
   back, and "Forgot password" by email is refused for them.
   **Owner decision, 14 Dec 10:33 UTC ("Yes"):** a password reset by an emailed link also removes all
   of the person's passkeys. A reset through an HR or admin setup code keeps them.
4. After a password sign-in, Munaxa offers a passkey once per device. "Not now" means it asks again in
   30 days. Nobody who already has a passkey is asked.

## What was built

| Repo | PR | State | What |
| --- | --- | --- | --- |
| munaxa-identity | [#79](https://github.com/munaxa/munaxa-identity/pull/79) | MERGED `aff1e6b` | ADR-0018. WebAuthn (`@simplewebauthn/server`; user verification required, discoverable, no attestation). New tables (RLS, global credential directory). Sign-in page button and autofill. Passkeys page (list, add, rename-free, remove with a confirmation pop-up). The offer after a password sign-in. Native app routes (`/api/auth/native/passkey*`, `/api/auth/native/account/passkeys*`). Organisation API `.../products/:product/sign-in`. Password rule on every sign-in path. Setup-code grace. Email reset refused. Two-admin reset removes passkeys. Notice email on every passkey added. `/.well-known/assetlinks.json` and `/.well-known/webauthn`. |
| munaxa-identity | [#81](https://github.com/munaxa/munaxa-identity/pull/81) | MERGED `7d090d1` | `POST /api/auth/oidc/sign-in-rule`: School reads and sets the rule with its client secret, for its own organisation only. An emailed "Forgot password" reset also removes all passkeys (owner decision) and the "password changed" email says so; a setup-code reset keeps them. |
| munaxa-work | [#168](https://github.com/munaxa/munaxa-work/pull/168) | MERGED `585ce6a` | ADR-0102. Admin Settings > Sign-in and passkeys. Passkeys link in the admin, `/me` and `/team` menus. Android app: passkey sign-in through Credential Manager, Me > Passkeys, the offer after password sign-in. iPhone: web page link (see limits). |
| munaxa-school | [#62](https://github.com/munaxa/munaxa-school/pull/62) | MERGED `8bcaea3` | ADR-0004. Settings > Sign-in and passkeys. Passkeys link beside Sign out. Staff apps answer `passkey_required` with "Continue in the browser". |
| munaxa-platform | [#457](https://github.com/munaxa/munaxa-platform/pull/457) (this report) | merged with this report | `identity_passkeys` (identity-passkeys.tf): `IDENTITY_PASSKEYS`, the Work app's keys bound to `work-mobile`, Work and operator hosts as related origins. Set `true` in nonprod.tfvars, **not applied**. |

Mockups: `/mnt/project-files/designs/2026-12-14-passkeys/` (10 pictures, web screens from the real
Identity page).

## Security review

Independent review in its own thread: [2026-12-14-munaxa-passkeys-security-review](../2026-12-14-munaxa-passkeys-security-review/).

- **Identity first pass:** 0 Critical, 0 High, 1 Medium, 4 Low, 6 Info.
- **All fixed in `f63c3d9`:**
  - M-1: a notice email on every passkey added.
  - L-1: the setup window is bound to the setup code's own reset token.
  - L-2: removing a passkey ends the account's other sessions.
  - L-3: accepted origins are set per client.
  - L-4: passkeys are managed only on Identity's own host.
- **Re-review:** 0 open C/H/M/L.
- **Work addendum:** 0 C/H/M/L, 3 Info.
- **School and Identity #81 addendum:** 0 C/H/M/L, Info only (I-12 to I-15), including the
  emailed-reset change (`6c3e157`).

## Limits (told to the owner)

- **iPhone app:** it cannot ask iOS for a passkey without Apple's Associated Domains, which need the
  Apple developer account. Until then, the Work iPhone app adds and removes passkeys on the web page,
  and does not show "Sign in with a passkey". If a company switches passwords off, its iPhone app
  users cannot sign in to the Work app until then; the websites still work. The School staff apps
  return from the browser through their app scheme in Testing, so they work on both phones through
  the browser.
- **Firefox:** it has no WebAuthn related origins. A passkey works on the Work host in Chrome, Edge
  and Safari; in Firefox people use their password, unless their company switched it off.
- **Existing sessions:** password sessions that are already open keep running after a rule change.
- **School "admins and HR":** School's roles are not known to Identity, so School offers two choices.
  It shows "Admins and HR only" only if the company chose it in Work.
- **Admins who lose their phone:** they use the two-admin reset, which removes their passkeys so the
  password works again.

## Open for the owner

- Answered 14 Dec: an emailed reset removes the passkeys (built in identity#81).
- Testing stays off. At the next start, the Identity, Work and School images need to be at or after
  these merges, and `identity_passkeys = true` gets applied with the owner's Approve.

## Tests run

- **Identity:**
  - Full suite 752/752 at `f63c3d9`, and 55/55 for the passkey and changed files after the main merge.
    The other failures were load-only in the parallel run, and each file passed on its own. The RDS
    certificate test needs a file that is not on this machine.
  - #81: 28/28 employee-number tests, including the School cases, and 34/34 edge tests. After the
    emailed-reset change: passkeys 20/20, email messages 7/7, native passkeys 9/9, api and config
    112/112.
- **Work:**
  - API `sign-in-rule.spec` 4/4. The employee portal is 40/40 and the manager portal 26/26.
  - Admin is 1222/1227 locally; the 5 failures also fail on main locally (duplicate React copy).
  - Flutter `passkeys_test.dart`, 7 tests, runs in CI only (no Flutter here).
- **School:** identity-sign-in and users suites 43/43, and the API and admin typechecks pass.
