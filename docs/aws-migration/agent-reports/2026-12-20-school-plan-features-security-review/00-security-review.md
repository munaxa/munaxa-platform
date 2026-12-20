# Security review: School bus tracking follows the plan (munaxa-school#67 + munaxa-control#36)

Date: 20 Dec 2026. Reviewer: independent review thread "Review School plan features security".
Scope, read-only on code: munaxa-school#67 at `6dbbc8c` (branch `claude/project-thread-cmic1q`) and
munaxa-control#36 at `8b64ca1`. Compared with Work (`apps/api/src/licensing/licensing.gate.ts`) and Docs
(`core/licensing/entitlement.guard.ts`, `@RequireFeature`). Nothing merged or deployed by the reviewer.

## Result

**0 Critical, 0 High, 1 Medium, 2 Low, 4 Info.** No way around the gate and no leak across
organisations was found. The open items are a rollout gap that would switch bus tracking off for
every existing hosted school, a driver-app behaviour after a plan change, and a structural hardening.

## What was checked [V]

| Check | Result |
| ----- | ------ |
| All 5 bus controllers (`bus` office, `bus` live, `driver`, `parent/bus`, `me/bus`) carry `@RequirePlanFeature(BUS_TRACKING)` at class level; no handler overrides it; none is `@Public` | OK |
| `PlanFeatureGuard` is a global `APP_GUARD` (app.module.ts), runs after JWT and permissions, before the controller-level `FeatureFlagGuard` | OK |
| Tenant used for the plan decision = `user.tenantId` from the JWT; the data layer uses the same value (`TenantContextInterceptor`), plus RLS and `TenantIsolationGuard` | OK, no cross-organisation path |
| `PUT /feature-flags/:key` refuses `enabled: true` when the plan leaves the module out; switching off always allowed; `modulePlanFeature` uses `hasOwnProperty` (no `__proto__`/`constructor` lookups) | OK |
| `GET /feature-flags` adds `includedInPlan`; fails closed (false) without a tenant; still needs `featureflag:manage` | OK |
| `CONTROL_PLANE` / `LICENSE_FILE` mode: `checkFeature(READ)` from `@munaxa/licensing`; a 404 (no subscription) or missing licence denies; writes still go through `ReadOnlyStateGuard` | OK, fails closed |
| `DATABASE` mode with no subscription: permissive (documented, unchanged, same as Work `LICENSING_MODE=NONE`) | Info-3 |
| Parent, student, driver access when the plan includes the feature: permissions unchanged; e2e test shows doors close on override off and reopen after | OK |
| Admin web: menu uses `moduleIsOn` (switched on AND in plan); Modules page disables the button outside the plan; Arabic text keeps "Munaxa" in Latin letters | OK |
| Control#36: only the portal catalogue list + note; the API accepts any key in the shared grammar, so `bus_tracking` can be sold. The note "other features recorded but not switched off" is true: no other School route uses `@RequirePlanFeature` | OK |

## Findings

### M-1 Medium: ticking Bus tracking on a plan does not reach existing schools

Control's "Save and sell" (`catalogue.service.ts` `sell()`) makes a new plan version, and existing
subscriptions keep the version they bought. So adding `bus_tracking` to the School plan does not give
it to the Testing school or to any current hosted customer. The moment an image with #67 reaches
them, buses, routes, the office live map, the Munaxa Driver app and the parents' and students' Bus
tab answer 403, even in the middle of a trip. The rollout note ("tick Bus tracking on the Testing
School plan") would not prevent this. `DATABASE`-mode schools on Starter also lose buses: the seed adds
the feature only to Professional and Enterprise.

Fix: state the real rollout steps in the PR, `docs/security/bus-tracking.md` and project memory. For
each existing School subscription that should keep buses, use Control "Change plan" to move it to the
new version that includes `bus_tracking`, or add a `bus_tracking` override, before the School image
with #67 is deployed.

### L-1 Low: driver app keeps sharing location after the plan drops mid-trip

`apps/mobile/lib/features/driver/driver_trip_controller.dart` `flush()` treats a 403 on
`/driver/trips/:id/points` as "no signal". It keeps the foreground location service running and
buffering until the driver taps End. The server never answers 409 (trip over), because the plan guard
answers first. Behaviour was the same before when the school switch was turned off, but a plan change
from Control now makes it more likely. Fix: on 403 in `flush()`, stop sharing and show a "bus
tracking not available" notice, as for `TripEndedException`.

### L-2 Low: the plan gate is opt-in per controller

Work decides the module centrally from each operation's permission (`featureFor(permission)`), so a
new endpoint cannot forget it. In School each bus controller must carry both `@RequireFeature` and
`@RequirePlanFeature`; a future bus controller with only the first would be open on a plan without
bus tracking. Docs uses the same opt-in decorator style as School. Fix (either): make
`FeatureFlagGuard` also assert `modulePlanFeature(key)` so one decorator does both, or add a spec that
fails when a controller has `@RequireFeature(BUS_TRACKING)` without `@RequirePlanFeature`.

### Info

1. Finance transport fares and admissions still create routes and assign students to them, and NFC
   `/transport/events` stays open. This is by design (fees and boarding records are core), but the
   `PlanFeature.BUS_TRACKING` comment says "buses, routes and stops"; rewording would avoid confusion.
2. On the Modules page a module outside the plan is shown as disabled, so a school cannot switch an
   already-on switch off there (the API allows it). It springs back on when the plan includes it again.
3. `DATABASE` mode with no subscription stays permissive (documented, unchanged).
4. A plan change takes up to about 90 seconds to apply per server process (30 s subscription cache
   plus 60 s licence cache).

Sent to the builder thread "Make School bus tracking follow the plan" for fixes. Re-check: [01-recheck.md](01-recheck.md).
