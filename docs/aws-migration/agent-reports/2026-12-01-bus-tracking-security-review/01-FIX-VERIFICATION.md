# Fix verification: bus tracking and app lock review

Date: 1 Dec 2026. Same reviewer, read-only. Heads checked: munaxa-school#48 `cc03a59` (fixes in `27b6301`),
munaxa-platform#280 `f96e600`. Finding numbers are those of `00-BUS-TRACKING-SECURITY-REVIEW.md`.

| Finding | Result | Evidence |
|---|---|---|
| M-1 sign-out does not stop sharing | **Fixed** | `AuthController.logout()` first calls `_stopDriverTrip(endOnServer: true)`: ends the trip on the server while the token still works (8 s timeout), then `ref.invalidate(driverTripProvider)`, whose `onDispose` stops GPS, timer, notification and drops the buffer. `forceUnauthenticated()` invalidates at once without a server call (never uploads with the next session). Mobile test added. |
| M-2 forgotten End shares the driver's movements | **Partly fixed** | New `IDLE` end: no move beyond 250 m (or nothing sent) for 20 min ends the trip, in `addPoints` and `closeExpired`, audited, e2e-tested. This covers a parked bus with the phone left still, and a phone switched off. It does **not** cover the case in the review: a driver who walks or drives away with the phone keeps moving, so the anchor keeps moving and sharing continues up to the flat 3 h. Residual (Low, accepted for Testing): add the round-time window for families, or end when the bus reaches the school / last stop, before real families. |
| L-1 lock not key-bound / enrolment change | Accepted by the thread (same as the Munaxa Work app) | No change. |
| L-2 lock fails open | **Fixed** | `SecureLockPreference.read()` returns `true` on error. Note: on a phone whose secure storage is permanently broken and that has no usable fingerprint or face, this loops between sign-in and the lock screen; acceptable, worth a log line. |
| L-3 recent-apps snapshot | **Fixed (Android)** | `munaxa/secure_screen` channel sets `FLAG_SECURE` while the lock is on (`ref.listen` on `enabled`). iOS still shows the snapshot; do it with the iOS build. |
| L-4 `test_schemes` in prod | **Fixed** | Validation `var.environment != "prod" \|\| !var.school_app_sign_in.test_schemes` plus `expect_failures` test `school_app_sign_in_test_schemes_refused_in_prod`. |
| L-5 last positions kept | **Fixed** | `end()` nulls `BusTrip.lastLat/lastLng/lastHeading/anchor*` and the bus's `lastLat/lastLng/lastSeenAt`. The 30-day path purge still runs only on the next trip start (unchanged; the path is office-only). |
| L-6 third-party map host | Deferred by the thread until before real families | No change. |
| I-1 timeouts not audited | **Fixed** | `closeExpired` now ends through `end()`, which writes `bus.trip.end`. |
| I-4 iOS background location | Noted for the iOS driver build | No change. |

Nit: in `bus-trip.logic.ts` the comment of `LIVE_FRESH_MS` now sits above `IDLE_RADIUS_M`.

**Verdict:** no Medium left fully open; M-2 is reduced to a Low residual (phone moving with the driver after the run). Both PRs may merge after CI under the standing rule.
