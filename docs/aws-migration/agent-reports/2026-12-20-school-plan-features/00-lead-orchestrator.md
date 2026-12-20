# School bus tracking follows the plan (20 Dec 2026)

**Asked by:** Tamer (owner), 20 Dec 2026, in the pricing thread: "Yes but in separate thread" to the offered small change. School should check its Control plan features, at least bus tracking and the driver app, so that **School Essentials** (no buses) and **School Complete** (bus tracking and the Munaxa Driver app) can be told apart by the plan. No other new feature.

**Result:** built and MERGED. **Not deployed.**

| PR | What | State |
| --- | --- | --- |
| [munaxa-school#67](https://github.com/munaxa/munaxa-school/pull/67) | `bus_tracking` plan capability enforced in the API, admin and Driver app | MERGED `94aef8a` |
| [munaxa-control#36](https://github.com/munaxa/munaxa-control/pull/36) | Control's Plans picker lists **Bus tracking** for School | MERGED `1c29cc7` |
| [platform#524](https://github.com/munaxa/munaxa-platform/tree/main/docs/aws-migration/agent-reports/2026-12-20-school-plan-features-security-review) | Independent security review: 0 C, 0 H, 1 M, 2 L, 4 Info. All fixed, re-check 0 open | MERGED |

## Before this change [V]

School enforced plan **limits** (students, staff, campuses, storage) but no plan **features**. Its feature list (`PlanFeature` in `packages/domain/src/subscription.ts`) had no bus tracking key at all. Bus tracking was gated only by the school's own module switch (`bus_tracking` feature flag), which the school admin turns on by themselves. Control's School catalogue said "does not yet switch any of them off". So the plan could not separate Essentials from Complete.

## What changed [V]

1. **New plan capability `bus_tracking`** ("Bus tracking and driver app") in `@school/domain`, paired with the `bus_tracking` module switch (`MODULE_PLAN_FEATURE`, `modulePlanFeature()`, own-property lookup only). The local (DATABASE-mode) seed puts it on Professional and Enterprise, not Starter.
2. **API, two layers:**
   - `FeatureFlagGuard` now also asserts the paired plan capability for any module switch, centrally (review L-2), through `SubscriptionService.assertFeature` (plan, per-school override, or Control licence). Platform staff are not plan-gated, as in `PlanFeatureGuard`.
   - `@RequirePlanFeature(PlanFeature.BUS_TRACKING)` on all five bus controllers: office bus/route/stop pages and live map (`/bus`), Munaxa Driver app (`/driver`), parents' Bus tab (`/parent/bus`), students' Bus tab (`/me/bus`).
   - The school cannot switch Bus tracking on while the plan leaves it out (403 with the upgrade message). `GET /feature-flags` adds `includedInPlan` to each switch.
3. **Admin website:** Modules page shows "Not included in your school's plan. Ask Munaxa to add it to your plan." (English and Arabic, "Munaxa" kept in Latin letters) with the switch disabled. The menu hides Transport when the plan leaves it out.
4. **Driver app:** a 403 on sending positions or on starting a trip now stops GPS sharing at once and says "Bus tracking is not available at your school. Sharing stopped." (review L-1). The parents' and students' Bus tab already showed "unavailable" on a 403.
5. **Control:** the School catalogue lists **Bus tracking** (13 features); its note now says School switches Bus tracking off when a plan leaves it out.
6. Not part of bus tracking, unchanged: fares, admissions transport choices, Areas master data and NFC bus events (`/transport/events`).

## Tests [V]

- API e2e `apps/api/test/bus-trips.e2e-spec.ts`: with the plan saying no, driver, parent and office bus routes return 403 and switching the module on returns 403; back on the plan they open again and `includedInPlan` is true.
- Flutter `apps/mobile/test/bus_tracking_test.dart`: a 403 on positions stops sharing with the new notice.
- Control spec: School catalogue has 13 features.
- CI green on school#67 (JS/TS lint, typecheck, test, build; Flutter analyze and test; security scans; images) and control#36.

## Rollout, BEFORE the next School image reaches Testing or a customer [O]

Control keeps each subscription on the plan version it bought. Ticking Bus tracking on a plan with "Save and sell" makes a **new version**, and existing subscriptions **do not** get it (review M-1). So, for every existing School subscription that should keep buses (the Testing school included):

1. In Control, tick **Bus tracking** on the School plan that should have buses (School Complete) and Save and sell.
2. For each existing School subscription that should keep buses, use **Change plan** to move it to that new version, or add a `bus_tracking` override.
3. Only then let the School image with #67 deploy.

Otherwise that school's buses, Driver app and parents' Bus tab stop, even mid-trip. Changes take up to about 90 seconds to apply (caches). A school with no subscription at all (pre-billing, DATABASE mode) stays permissive.

## Owner rules followed

No new feature beyond the approved change; nothing deployed; Testing not started; "Munaxa" never translated.
