# School: Subscription page and Platform Console leftovers removed

Date: 22 Dec 2026. Repository: munaxa-school. PR: [munaxa-school#74](https://github.com/munaxa/munaxa-school/pull/74), merged as `aa7d758`. Not deployed.

## Owner ask
Tamer (22 Dec, 07:27 and 07:30 UTC): "In munaxa school why there is a subscription tab? And why its not managed by munaxa control like work does?" then "Yes remove it and all the related to it. Also, what about its own admin console?"

## Findings before the change [V]
- School was already licensed by Munaxa Control (`LICENSING_MODE=CONTROL_PLANE`, required in production). The Settings > Subscription tab could not change anything Control decides.
- The tab showed School's own plan name, prices, billing cycle and renewal/trial dates from School's local plan tables, not from Control.
- **Request upgrade** saved an `UpgradeRequest` row in School's own database. Nothing sent it to Control, so the owner would never have seen it.
- School's Platform Console was removed on 26 Nov (munaxa-school#34). Leftovers: about 20 `platform:*` permissions that no endpoint checked, a reserved "munaxa-platform" tenant constant (the tenant was never created), the console Feature Catalogue seed, and about 17 console/billing tables that no code reads or writes.

## What changed (munaxa-school#74) [V]
- Admin: removed the Settings > Subscription page, `lib/subscription.ts`, its menu entry and `nav.subscription` (EN/AR).
- API: removed `GET /v1/subscription`, `/plans`, `/upgrade-requests` and `POST /upgrade-requests`, with their DTO and service/repository code (summary, plan list, upgrade requests, trial and days-remaining helpers) and `PricingService` (price books).
- Permissions: removed `subscription:read`, `subscription:upgrade-request` and all `platform:*` console permissions. The Munaxa staff (platform) roles stay, because of the 1 Dec owner decision that Munaxa staff still sign in with two-step. They keep `support:impersonate`, `audit:read` and `featureflag:manage`. The roles list now hides retired permission keys that may still be in the database. This matters because the boot-time sync only adds rows and never removes them.
- Built-in plan list: prices and the console Feature Catalogue seed removed. The list remains only as the `LICENSING_MODE=DATABASE` stand-in for Control on a developer's computer and in tests. Production refuses that mode.
- Storage reconcile job no longer excludes the never-created console tenant.
- `docs/ops/new-school.md` updated.

## Unchanged [V]
The licence source (Control / licence file), the read-only and plan-feature guards, the student/staff/campus/storage limits, capacity checks and usage reporting all work as before.

## Checks [V]
CI on the PR head `34cc4ec` was green: Lint · Typecheck · Test · Build (JS/TS), Security scans and the API/migrate/admin image build. Local runs were not possible: the private `@munaxa` packages cannot be installed in this session.

## Open [O]
- The owner was asked on a decision card whether to delete the unused console and billing tables: UpgradeRequest, PriceBook, Coupon, Trial, PlanChangeHistory, PlanVersion, FeatureCatalog, BillingProfile, BillingInvoice and its lines, payments, refunds, payment methods, contacts and tax rates, WebhookEndpoint/Delivery, plus the plan price columns. Deleting them cannot be undone, so it waits for the owner's answer. `Organization` is in use (school groups) and stays.
- Not deployed. School picks this up at its next Testing deploy.
