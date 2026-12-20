# Security review: simpler Control website (munaxa-control#35)

- **Date:** 20 Dec 2026
- **Reviewed:** [munaxa-control#35](https://github.com/munaxa/munaxa-control/pull/35), branch `claude/project-thread-cklg94`, head `8921e1a` (all seven simplifications the owner picked).
- **Asked by:** the builder thread "Simplify the Control website". Reviewer did not push code or merge.
- **Method:** read the diff and the code around it in Control, and the Identity and Docs/Work cloud-setup code it relies on (`munaxa-identity` main: `oidc-organisations.service.ts`, `identity_create_organisation`). CI "Format · Lint · Typecheck · Test · Build" was green on `8921e1a` **[V]**. Tests were not run locally.

## Result

**0 Critical, 0 High, 0 Medium, 2 Low, 6 Info.** No customer can attach to another customer's organisation through "Add an app" **[V]**. Both Lows were sent to the builder thread to fix on the same PR.

| ID | Severity | Finding | Status |
| --- | --- | --- | --- |
| L-1 | Low | "Save and sell" / "Stop selling" can strand a running cloud setup | Fixed in a8dec7b |
| L-2 | Low | A failed new-organisation request can block the real owner's Add an app | Fixed in a8dec7b |
| I-1 | Info | Ownership proof for `existingOrganisation` holds | No change |
| I-2 | Info | Direct `POST /admin/onboarding` join check is looser than the Add an app check (pre-existing) | Optional |
| I-3 | Info | `GET /admin/customers` shows nothing new to `customers:read` | No change |
| I-4 | Info | `sell` / `stop-selling` match publish/retire | No change |
| I-5 | Info | New portal server actions | No change |
| I-6 | Info | JOD price unit change is consistent | No change |

## Findings

### L-1 Save and sell / Stop selling can strand a cloud setup still running

A cloud setup (`tenant_onboarding`, PENDING) stores the `planVersionId` it was asked with. When the app reports done, `OnboardingService` links the tenant first and then calls `subscriptions.create`. That call uses `sellable()`, which refuses a version that is not `PUBLISHED` (`subscriptions.service.ts` ~705). If an operator presses "Save and sell" on that plan (which now retires every earlier version) or "Stop selling" while the setup runs, the report fails with `PLAN_VERSION_NOT_PUBLISHED` on every retry. The request stays PENDING, the tenant is linked, and it has no subscription or licence. Manual Retire could cause this before, but now it can happen on every price edit.

**Fix [R]:** on completion, accept the version the request was approved with (it was checked as published when asked), or make sell/stop-selling refuse or warn while a PENDING onboarding uses a version they would retire. Add a test.

### L-2 A failed new-organisation request can block the real owner

`requestIn` checks other customers' requests (`elsewhere`) only when joining an existing organisation. A request that makes a **new** organisation with a key that another customer already uses is not refused by Control. Identity refuses it (`organisation_taken`), so it ends FAILED, but the row stays. It keeps the `uq_onboarding_product_organisation` slot and trips the `elsewhere` check. After that, the real owner can no longer use "Add an app" on its own organisation. This takes an operator mistake (or a careless typed key), not a customer action, and it causes no data exposure. This PR makes joining the customer's organisation the normal Add an app path, so the block is more likely to be hit.

**Fix [R]:** in `requestIn`, also refuse a new organisation that another customer's onboarding, tenant link (`tenant_ref` / `display_name`) or reported label already names, the same check that `checkOwnOrganisation` runs. Add a test.

### I-1 Ownership proof for existingOrganisation holds

`checkOwnOrganisation` now also counts organisations from this customer's own `DONE` requests with `existingOrganisation = false`. `requestIn` counts the same rows when they name the same organisation. Checked chain **[V]**:

- Such a row becomes DONE only when Identity answered `created`, or `exists` because the **same product client** already serves that key (`identity_create_organisation`). Without a Control approval, an organisation another client made answers `taken`, and the setup fails.
- For the same client to serve it already, an earlier request for the same product and key must exist. `uq_onboarding_product_organisation` and the `taken` check in `requestIn` refuse that for any customer.
- A request's `customerId` never changes. Only status, failure, attempts and links are updated, and no route deletes requests.
- Another customer is also refused by `checkOwnOrganisation`'s tenant-link/label check and by `requestIn`'s `elsewhere` check. `simpler-control.e2e.spec.ts` tests the refusal.

### I-2 The direct onboarding route is looser (pre-existing)

`POST /admin/onboarding` with `existingOrganisation` accepts any organisation for a customer that has any Docs or Work link, unless another customer's request named it. `checkOwnOrganisation` is stricter. This PR does not change that. Aligning the two would be a hardening step, and it is optional.

### I-3 Customers list

`GET /admin/customers` now returns each app, the latest live subscription state, and counts per chip. `GET /admin/customers/:id` already shows the same subscription data under the same `control:customers:read`, so nothing new is exposed. The chip filter is a fixed enum. Each list call runs about eight count queries, which affects performance only.

### I-4 Plans: sell and stop selling

`POST /admin/plans/:id/sell` and `/stop-selling` need `control:catalogue:write`, as publish and retire already do. They use the same terms schema, run in one transaction and audit each step (drafted, published, retired). `uq_plan_version` guards two concurrent sells. Customers keep the version they bought.

### I-5 Portal server actions

The new actions (`addAppsGuided`, `changePlanTo`, `setPaymentSchedule`, `endApp`, `moveServer`, `activateCode`, `withdrawLicence`, `editCustomer`, `savePlan`, `stopSelling`) call the API with the operator's own session. The API checks permissions and validates bodies with strict zod. `addAppsGuided` checks the customer id format and forwards JSON that the API validates strictly. `backTo` accepts only same-site paths. Most ids are not format-checked in the portal, the same pattern as the existing actions, and the API is the authority.

### I-6 JOD price unit

`priceMinor` is stored unchanged. The old form asked for "minor units" (fils for JOD), so old display at /100 was wrong. Now entry multiplies by 1000 and display divides by 1000 (`currencyExponent`: JOD, KWD, BHD, OMR = 3). Prices entered before this change in Testing now show their true value, which is 10 times smaller than the old wrong display. `priceMinor` is used only by the catalogue. Licences, setup files and subscriptions do not carry it, and Control has no invoices, so no licence values change **[V]**.
