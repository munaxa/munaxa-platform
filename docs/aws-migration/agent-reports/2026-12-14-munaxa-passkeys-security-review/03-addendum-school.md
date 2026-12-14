# Addendum 03: passkeys in Munaxa School (munaxa-identity#81, munaxa-school#62)

**Date** 14 Dec 2026 · read-only review of [munaxa-identity#81](https://github.com/munaxa/munaxa-identity/pull/81)
(`POST /api/auth/oidc/sign-in-rule`) and [munaxa-school#62](https://github.com/munaxa/munaxa-school/pull/62)
(Settings > Sign-in, Passkeys link, staff apps). identity#79 is merged (`aff1e6b`). Reviewer does not merge.

**Result: 0 Critical, 0 High, 0 Medium, 0 Low, 3 Info.**

## What was checked [V]

- **Identity route.** Same trust as the existing School routes for staff invitations and setup codes:
  client authenticated by its secret, client must be in `IDENTITY_OIDC_INVITE_CLIENTS`, and only an
  organisation that client serves (`organisationFor`). Read without `password_rule`; a change is
  validated against the three rules (and refused unless passkeys are on), saved and written to the
  chained audit trail with the client and School's `requested_by` (shape-checked, audit only).
  Server-to-server only, on the sign-in budget at the edge.
- **School API.** `GET|PUT /api/v1/sign-in-rule` needs `user:manage`. The organisation comes from the
  caller's own tenant row, never from the request, so a School admin cannot name another
  organisation. A change also needs the admin's School sign-in in the last 15 minutes and writes
  School's own audit line. Identity's answer is shape-checked; error text is cut and limited to
  `[a-z_]` before it is shown.
- **Passkeys link** is a public redirect to Identity's own Passkeys page built from configuration
  (fixed path, language `en`/`ar` only): no open redirect. Adding and removing happen on Identity's
  host with all its checks.
- **Staff apps.** `passkey_required` is shown as "Continue in the browser", where Identity's page has
  the passkey button. No key handling in the School app.

## Info

- **I-12** Identity cannot re-check School's administrator; it trusts School's client, as it already
  does for invitations and setup codes. The builder's reasoning (ADR-0018 "School's setting") holds
  for lock-outs: the rule only refuses the password of someone who already has a passkey. The other
  direction remains: a School `user:manage` administrator can set the rule back to "everyone", which
  also turns passwords back on for Work administrators and HR in an organisation using both products.
  Every change is audited at Identity with the School user. Owner awareness only.
- **I-13** School's "recent sign-in" is the user's last sign-in (`lastLoginAt`), not this session's,
  so an older session of the same person passes while they signed in elsewhere in the last 15
  minutes. Same pattern School already uses for setup codes; acceptable for a setting that cannot
  lock anyone out.
- **I-14** School's settings page shows only the people counts, not the admins/HR counts. Display only.
