# Two-step (MFA) page: product colours, shield emblem, six digit boxes

Date: 1 Dec 2026. Thread: "Make Munaxa sign-in look like the apps". Nothing deployed by this thread.

## Owner asks (Testing, 11:21-11:25 UTC)

1. Signing in to Work, the two-step page was in different colours. Check Work, School and Docs.
2. School still had the old colour.
3. How does someone who lost their two-step device get back in?
4. Redesign the two-step page: Munaxa logo inside a shield, and a six-digit code field.

## Findings and changes

| # | Finding | Change | PR |
|---|---------|--------|----|
| 1 | Work signs in with Identity's session (`/api/auth/login?product=work`). The redirect from sign-in to `/api/auth/mfa` dropped `product`, and the MFA page could only read it from an OIDC `returnTo` (School, Docs). So Work's two-step page fell back to Group colours. School and Docs (OIDC clients `school-…`, `docs-…`) were already right. | `product` is carried on every redirect into, within and out of the two-step pages (hidden form field, error redirects, back-to-sign-in link). Value goes through `productOf` (fixed list); cosmetic only. Work's `mfa.enrol` next-step link now says `?product=work`. | munaxa-identity#55 (16f67be), munaxa-work#88 (97b034f) |
| 2 | Testing runs Identity 02e8463 / School 7106ec9; the abyssal teal School colour (identity#54, platform#270) merged after that apply. | None here: appears at the next Testing update. | - |
| 3 | Lost device today: (a) 10 single-use recovery codes from setup, typed in the two-step page; (b) without codes, only the operator `mfa-reset` (ticket, out-of-band identity check, second operator; `docs/runbooks/mfa.md`). Gaps: no organisation-admin reset; no page for a signed-in person to get new recovery codes (API only). | Owner said yes to both; built in thread "Let admins reset staff two-step sign-in". | - |
| 4 | Redesign. | Shield in the product colour with the Munaxa symbol (CSS mask of platform `group/logos/symbol.png`, data: image already allowed by the page CSP) on the code and setup pages. Code is one real input drawn over six boxes: typing, paste and `autocomplete="one-time-code"` autofill work with no script; one labelled field for screen readers; `maxlength=6`, `pattern=[0-9]{6}`; digits left-to-right on Arabic pages. Recovery code behind a "Lost your phone? Use a recovery code" disclosure in the same form. | munaxa-identity#55 |

Security: no change to what is accepted or who signs in. The page still has no script; CSP unchanged (`style-src` hash, `img-src data:`). Tests: `packages/testing/src/mfa-page.test.ts` (product carried, OIDC fallback, shield, six-digit field, recovery disclosure, RTL). CI green on both PRs.

![Two-step page: Work, School (Arabic), Docs (dark, error), Group (phone), Work setup](two-step-page-all-products.png)
