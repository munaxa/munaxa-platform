# Re-check 01: L-1 fix in munaxa-docs#219 at `04ef259`

Date: 23 Dec 2026. Read only.

## L-1: fixed [V]

`abandonFederatedSignIn(state)` (`apps/web/src/lib/auth.ts`) now spends the binding first, then
reports the flow as one-step **only** when the callback's `state` is present, not empty, and its
digest equals the binding's `stateDigest` (a binding without a `stateDigest` also counts as not
one-step). The callback route passes `params.get('state')`. A link from another site carrying
`error=access_denied` without this browser's state now ends on the failure page and starts nothing.

The real fallback still works: Identity's error redirect (`back()` in `oidc-provider.service.ts`)
always echoes the request's `state`, so a genuine `access_denied` for Munaxa staff still carries
the matching state.

New unit test covers a wrong, a missing (`null`) and an empty state; the builder reports
`auth.spec` 16/16. Only `route.ts`, `auth.ts` and `auth.spec.ts` changed since `23f94cf`. The PR
text about Identity's organisation choice was corrected (I-1).

## Status

**0 Critical, 0 High, 0 Medium, 0 Low open.** Info I-1 to I-5 unchanged (no action needed).
