# Munaxa sign-in looks like the app, and School no longer asks for a school code

**Date:** 1 Dec 2026 · **Thread:** "Make Munaxa sign-in look like the apps" · **Status:** merged, nothing deployed (Testing images go out in the next Testing apply)

## Owner request

Tamer, 1 Dec 2026 08:26 UTC, after testing School in Testing: *"when i open school ... it ask me about the code and after type it redirect to another login with different colors, why it not username password and code without redirect"*. He accepted that the redirect to Munaxa sign-in is standard single sign-on and should stay ("Ok if this is the best practice"). The goals were to (1) make the sign-in pages look like the app, and (2) drop the school-code step.

## What was done

| PR | Merged | What |
| --- | --- | --- |
| [munaxa-identity#53](https://github.com/munaxa/munaxa-identity/pull/53) | main `02e8463` | Identity pages take the product's colours and lockup. A multi-organisation OIDC client may omit `organization`. "Munaxa" is in Latin letters in every Arabic page and email. Review lows L-1 and L-4 fixed. |
| [munaxa-school#45](https://github.com/munaxa/munaxa-school/pull/45) | main `7106ec9` | Sign in with Munaxa without a school code. `/auth/identity/enabled` returns `schoolCode`. The school-code field is behind a link. Review low L-3 fixed. |

### 1. The sign-in pages look like the app (Identity, cosmetic only)
- These pages are drawn in the palette and with the horizontal lockup of the product that sent the person: School (teal), Work (burgundy) or Docs (green). That covers sign-in, two-step verification, choose and switch organisation, company sign-in, and the password reset, invitation and join pages. Every other page keeps the Munaxa Group navy.
- The product comes from `?product=` (`work | school | docs`) or from the first word of the OIDC `client_id` in `returnTo` (`apps/api/src/ui/product.ts`). It only changes the colours, the logo and the product name in the title. It never affects redirects, organisations or access.
- All palettes are in the one stylesheet, chosen by `<html data-product>`, so `PAGE_CSP` is unchanged in shape: one style hash and `img-src data:`. The lockups are 64 px data URIs of 3 to 4 KB each, generated from `@munaxa/platform` assets (`apps/api/src/ui/lockups.ts`).
- Screens: [screens/](screens/).

### 2. No school code
- **Identity:** a `*` client's authorize may omit `organization`. Without a session, the person signs in by email address alone. With a session in an organisation the client serves, that organisation gets the code. If the person is a member of a served organisation but signed in to another, they see the switcher and must click (R-5). If they are a member of none, the answer is `access_denied`, audited. Under `prompt=none` the answer is `login_required`. Only the person's own memberships are read, and they are checked against the client's grants at that moment.
- **School:** `start` with no school code uses the deployment client with no `organization`. The callback verifies the id token as before and maps `org` to the ACTIVE school whose `Tenant.identityOrganisation` it is, served by the deployment client. Otherwise it returns `NO_SCHOOL`, and the page points to "Have a school code?". If a deployment has exactly one school client, as Testing does today, that school is used. The school-code field stays available behind a link and inside the emergency password form.

### 3. Brand
- Every Arabic Identity page and email (مُناخة, منكسا) and School's ar.json now use Latin "Munaxa", "Munaxa Work", "Munaxa School" and "Munaxa Docs". School's ar.json overlapped with school#46 from the "Stop translating Munaxa" thread, and the merge conflict was resolved. Docs was handed to that thread.

## Security review

Independent review: [2026-12-01-sign-in-look-security-review/](../2026-12-01-sign-in-look-security-review/). It found 0 Critical, 0 High, 0 Medium and 4 Low.

| ID | Outcome |
| --- | --- |
| L-1 default organisation catches no-organisation product sign-ins | Fixed: such a sign-in never uses `IDENTITY_DEFAULT_ORGANISATION` (`withoutDefaultOrganisation`). |
| L-2 several served schools: the session's one is used silently; the switcher lists all organisations | Accepted, the same as ADR-0010 residual 3. No extra access. |
| L-3 own-client schools on the no-code path see "no account" | Fixed: a new `no-school` message points to "Have a school code?". |
| L-4 "You are signed in" page without a session check | Fixed: it checks the session and offers sign-in otherwise. |

## Tests
- Identity CI `verify` is green: 600+ integration and unit tests, including the new authorize-without-organisation tests, page-colour tests and the brand test.
- School CI is green: lint, typecheck, unit tests and e2e, including unit tests for the no-code start and callback and e2e tests for `enabled` and `start`.

## Deployment notes
- No configuration or secret change. Testing needs new Identity and School images from these commits or later. These were handed to the "Set up one Munaxa Test company for all apps" apply (platform#268).
- Mobile School apps can also call `start` without `school`. Their screens were not changed in this work.
