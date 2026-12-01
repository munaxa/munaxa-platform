# School bus tracking from the driver's phone (1 Dec 2026)

**Status: DONE in repo, merged. Testing switch HELD BACK: the owner chose "Not yet" (1 Dec 16:40 UTC), so Testing keeps School e587509 and the School pin on main was put back (follow-up PR). When the owner says go, re-apply the pin described below.**

Owner request (1 Dec 13:19 UTC): track school buses with the driver's phone GPS, no hardware.
Owner card 13:25 UTC "Yes, as recommended". Owner 13:26 UTC: test Android first, iPhone later.
Owner 13:59 UTC: fingerprint or face sign-in after the first username and password sign-in, switched
on from the app. Owner 14:01 UTC: senior Flutter quality.

## What was built

| Piece | Where | State |
| ----- | ----- | ----- |
| Trips and positions: Start trip / End trip, a point every 10 s only during a trip, automatic end after 3 h, or after 20 min within 250 m (forgotten End trip), trip paths kept 30 days for the office only, every end audited | munaxa-school#48 (`87f4936`), `apps/api/src/advanced/bus-trips`, migration `20261201140000_bus_trips` | [V] merged, CI green |
| Families see only their own child's bus, only on its round, only while the trip runs | same, `bus-trip.service.ts` | [V] e2e tests |
| Munaxa Driver app (new Flutter flavor `com.munaxa.driver`): big Start/End, keeps sharing in the background with a visible notice, offline queue, sign-out ends the trip | `apps/mobile` | [V] 34 Flutter tests |
| Bus tab in the parent and student apps: live map (MapLibre, OpenStreetMap data), stop list, "waiting" when no fresh position | `apps/mobile` | [V] |
| Office: Transport > Live buses: live map, end a trip, place stops on the map, trip history with path | `apps/admin` (maplibre-gl 6.19.0, worker self-hosted, CSP `worker-src 'self'`) | [V] |
| Teacher and Driver apps sign in with Munaxa: `IDENTITY_APP_REDIRECT_URI` list + `return` parameter, Testing-only `IDENTITY_APP_TEST_SCHEMES=allowed` | munaxa-school#48; munaxa-platform#280 (`school_app_sign_in`, refused in prod with test schemes) | [V] |
| Fingerprint or face sign-in, same rules as the Work app: opt-in after a successful check, fingerprint/face only (never the phone PIN), asks again after 5 min away, "Sign in with my password instead" signs out and turns it off, screens hidden from screenshots while on (Android) | `apps/mobile/lib/core/security/app_lock.dart` | [V] 11 tests |
| Android test apps (Driver, Parent) built by CI for `school.test.munaxa.com` | artifact `munaxa-android-test-apps` | [V] |

## Security review

Independent review in its own thread (report on munaxa-platform#282). Fixed: M-1 forgotten trip,
M-2 sign-out ends sharing, L-2 lock fails closed, L-3 FLAG_SECURE, L-4 prod refuses app test schemes,
L-5 last position cleared at trip end. Re-check passed; both PRs cleared to merge.

Accepted or deferred **[O] before real families**:

- **M-2 residual (Low):** a driver who walks or drives off with the phone still sharing keeps sharing up
  to 3 h. Before real families: a family-visibility window tied to the round time, or automatic end at
  the school or last stop.
- **L-6:** map tiles come from OpenFreeMap (no key, no fee). Self-host the regional map file on AWS
  before real families.
- **L-1:** fingerprint enrolment changes are not detected, same as the Work app (accepted).
- iPhone: the driver flavor needs background location settings and an Apple Developer account
  (TestFlight) when iPhone testing starts.

## Testing switch (this PR)

- School api, admin (-nonprod) and migrate pinned at `87f4936` (publish run 46668576622; listed in
  `dssl-exception.tf`, D-SSL until 8 Dec).
- `school_app_sign_in = { returns = [teacher, driver], test_schemes = true }`.
- Expected plan: 4 task definitions replaced (school-api, school-admin, school-migrate,
  school-provision), nothing created or destroyed.
- After the owner's apply and the next start: run the School migration, turn on `bus_tracking` for the
  Testing school, add a demo bus, route and stops, give the owner the BusDriver role, then the owner
  installs the two Android apps.

## Links

- munaxa-school#48 merged `87f4936`
- munaxa-platform#280 (`school_app_sign_in`)
- Design: Claude Doc posted in the thread, approved 13:25 UTC
