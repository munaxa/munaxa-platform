# Re-check of the fixes: control#35 at a8dec7b

- **Date:** 20 Dec 2026
- **Re-checked:** commit `a8dec7b` on [munaxa-control#35](https://github.com/munaxa/munaxa-control/pull/35) ("Fix review L-1 and L-2"), diff against `8921e1a`.

## Result

**Both Lows are fixed. 0 Critical, 0 High, 0 Medium and 0 Low remain open** **[V]**, read from the diff.

| ID | Fix | Verdict |
| --- | --- | --- |
| L-1 | When a cloud setup completes, `subscriptions.create` gets `soldEarlier: true`. `sellable()` then also accepts a **RETIRED** version, but never a DRAFT. Only `OnboardingService` sets the flag (`git grep` finds no other place). The public `POST /admin/subscriptions` body is a non-strict zod object, which drops unknown keys, so an operator cannot send it. | Fixed |
| L-2 | `requestIn` now calls `refuseIfElsewhere` for both new and joined organisations. It answers 409 `ORGANISATION_OF_ANOTHER_CUSTOMER` when another customer's request, tenant link (`tenant_ref` / `display_name`) or reported Docs/Work label names the key, so no row is created and the name is not held. | Fixed |

The builder reports API 143/143 tests passing, with two new tests (L-1, L-2) in `simpler-control.e2e.spec.ts`. CI on `a8dec7b` was still running at the time of this re-check.

Cosmetic only: in `onboarding.service.ts` the doc comment "The tenant, linked once ..." now sits above `refuseIfElsewhere` instead of `linkOnce`.
