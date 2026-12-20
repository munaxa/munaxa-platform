# Re-check of fixes: munaxa-school#67 at `34346a0`

Date: 20 Dec 2026. Read-only. control#36 unchanged (`8b64ca1`).

| Finding | Fix | Verdict |
| ------- | --- | ------- |
| M-1 rollout | PR description, `docs/security/bus-tracking.md` and project memory now say: before an image with #67 reaches an environment, move each existing School subscription to the new plan version with "Change plan", or add a `bus_tracking` override; local Starter has no bus tracking; caches up to about 90 s. | Fixed (documentation; the step itself is an operator action at the next School deploy) [O] |
| L-1 driver GPS | `BusApi.sendPoints` maps 403 to `BusTrackingUnavailable`; `DriverTripController.flush` stops sharing and shows the new `DriverNotice.unavailable` (EN/AR string); a 403 on trip start shows the same notice; Flutter test added. | Fixed [V] |
| L-2 opt-in gate | `FeatureFlagGuard` now also calls `SubscriptionService.assertFeature` for `modulePlanFeature(key)` (platform principals skipped, as in `PlanFeatureGuard`), so any route behind the `bus_tracking` switch is plan-gated centrally. `SubscriptionModule` is `@Global`, so the guard resolves in every module. `@RequirePlanFeature` stays as a second layer. | Fixed [V] |
| Info-1 wording | `PlanFeature.BUS_TRACKING` comment now says fares, admissions transport choices, Areas and `/transport/events` are not part of it. | Done |

CI on `34346a0`: JS/TS lint, typecheck, test and build; Flutter analyze and test; security scans; images: all success [V].

Cosmetic only: in `docs/security/bus-tracking.md` the new "mid-trip" row sits after a blank line, so it renders as a separate line, not as part of the rules table.

**Result: 0 open Critical, High, Medium or Low.** Info-2 to Info-4 stay as noted (no change needed). The reviewer does not merge school#67 or control#36 and deploys nothing.
