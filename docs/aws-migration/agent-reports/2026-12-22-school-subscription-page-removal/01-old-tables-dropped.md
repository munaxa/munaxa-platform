# Addendum: old console and billing tables dropped

Date: 22 Dec 2026. PR: [munaxa-school#75](https://github.com/munaxa/munaxa-school/pull/75), merged as `5874fb3`. Not deployed.

## Owner decision [V]
On the decision card "Delete School's old billing and console tables from the database too?", Tamer picked **Delete the old tables** at 08:09 UTC on 22 Dec 2026.

## What changed [V]
Migration `20261222090000_drop_platform_console_tables`:
- Drops 17 tables: UpgradeRequest, PriceBook, Coupon, Trial, PlanChangeHistory, PlanVersion, FeatureCatalog, BillingProfile, BillingInvoice, BillingInvoiceLine, BillingPayment, BillingRefund, BillingPaymentMethod, BillingContact, BillingTaxRate, WebhookEndpoint and WebhookDelivery. Their RLS policies are dropped with them.
- Drops the 7 enums that only those tables used.
- Drops the plan price columns (`SubscriptionPlan.priceMonthly`, `priceYearly`, `currency`) and `TenantSubscription.couponId` / `planVersionId`.
- Kept: Organization (school groups, in use) and the plan, subscription, feature, override, usage, licensing-state and stored-object tables.

## Checks [V]
- The first CI run failed: `BillingInvoice` could not be dropped because the RLS policy on `BillingInvoiceLine` reads it. `WebhookDelivery` has the same kind of policy on `WebhookEndpoint`. The fix drops each child table before its parent.
- Locally on Postgres 16, `prisma migrate deploy` applied every migration from scratch. Comparing that database with the schema showed one difference, which was already there before this change: a column default on `EmployeeNumberCounter.updatedAt`. None of the dropped tables appeared.
- CI on `70e2705` passed: Lint · Typecheck · Test · Build (JS/TS), Security scans and Images.

## Irreversible [O]
The migration runs at the next School deploy and permanently deletes these tables. They hold only test rows, because School has no real customers.
