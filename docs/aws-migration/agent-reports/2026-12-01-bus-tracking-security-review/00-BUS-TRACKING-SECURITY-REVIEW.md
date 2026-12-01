# Independent security review: live bus tracking, staff app sign-in returns, fingerprint or face lock

Date: 1 Dec 2026. Reviewer: independent Claude thread "Review bus tracking and app unlock security"
(read-only; no code changed, nothing deployed, no AWS call made).

Requested by the coordinator for the thread "Add bus tracking with a driver app", after the owner's
messages of 1 Dec: 13:19 UTC "the drivers app will send the location via gps to track the bus" and
13:59 UTC "The app should use face or fingerprint to login beside the username and password".

## Scope (heads reviewed)

| PR | Head | What it does |
|---|---|---|
| munaxa-school#48 (draft) | `5c13611` | Server bus trips (`apps/api/src/advanced/bus-trips`), migration `20261201140000_bus_trips` (RLS), `BusDriver` role / `bus:drive`, `PATCH /bus/routes/stops/:id/location`; multi-app return list `IDENTITY_APP_REDIRECT_URI` + `return`, Testing-only `IDENTITY_APP_TEST_SCHEMES=allowed`; office Live buses page (`apps/admin` fleet/live*, CSP, MapLibre 6.19.0 worker in `public/`); mobile Munaxa Driver flavour, parent/student Bus tab, app lock (`core/security/app_lock.dart`, `features/settings/app_lock_widgets.dart`) |
| munaxa-platform#280 | `b07f4a0` | Terraform `school_app_sign_in {returns, test_schemes}` into the school-api environment |

Rules documents read: `docs/security/bus-tracking.md`, `docs/security/identity-sign-in.md`.

## Verdict

**0 Critical, 0 High, 2 Medium, 6 Low, 6 Info.** The server-side access rules for locations are sound.
Both Mediums are on the phone side (sharing that does not stop when it should) and should be fixed
before school#48 leaves draft. The Lows can be fixed in the same PRs; L-4 is one Terraform validation in platform#280.

## What holds (checked in code)

1. **Only the assigned driver shares.** `startTrip` finds the bus with `driverId = caller's Employee` under a per-bus advisory lock; `addPoints` and `endTrip` select the trip by `driverId`; a bus moved to another driver or deleted ends the trip (`OFFICE`) on the next upload. `DriverController` needs `bus:drive`, which only `BusDriver` (self-service + `bus:drive`) and `*` roles hold.
2. **Positions only inside an open trip.** Ended or expired trips answer 409 and store nothing; one open trip per bus (partial unique index + lock); 3 h automatic stop; points filtered by time window, 60 s clock skew, accuracy 200 m, (0,0), 3 s gap and 150 km/h; at most 120 per upload, DTO-validated ranges.
3. **Tenant isolation.** `BusTrip` and `BusTripPoint` have `ENABLE` + `FORCE ROW LEVEL SECURITY` with the standard `tenant_isolation` policy; every query runs through `TenantRepository.run`; the raw `SELECT … FOR UPDATE` is also under RLS. A bus id of another school is invisible, so `not_your_bus`.
4. **Families.** `parent/bus` calls `assertChildAccess` (ParentStudent link; staff with `transport:read` but no Parent profile get 403). `me/bus` uses `requireStudentId` (403 for anyone without a Student profile). Only the child's route, their own stop, and buses serving the child's round; a position only for an open trip of the round the child rides. No bus id, driver name or phone in the family answer.
5. **Office.** `bus/live`, `bus/trips`, trip points need `bus:read`; ending a trip and placing a stop need `bus:manage`; stop coordinates validated with `IsLatitude`/`IsLongitude`; trip range at most 31 days, 500 trips, 5,000 points.
6. **App return addresses.** `return` must equal one configured address exactly (`indexOf`), `return` without `app` is refused, an unknown one stays on School's own page. Only the index (1..7, validated by `decodePending`) is stored, in the `__Host-` binding cookie; a tampered index can only pick another configured address. No open redirect. The hand-off stays PKCE-bound. Configuration refuses query/fragment, duplicates, more than 8, and app schemes in production unless `IDENTITY_APP_TEST_SCHEMES=allowed`, which is logged at start-up.
7. **Live buses page.** Markers use `textContent` (no HTML injection); CSP adds only the map style origins (https only) to `connect-src` and `worker-src 'self'`; polling every 10 s only while visible; `maplibre-gl` pinned exactly to 6.19.0 in `package.json` and the lockfile.
8. **App lock basics.** Turning it on needs one successful check first; biometric only (no device PIN fallback); covered with `Offstage` so the app is out of hit-testing and accessibility; covered while the saved switch is still being read; cleared on sign-out and when no session exists; "sign in again" signs out properly.
9. **Location permissions** are in the driver flavour's manifest only (foreground service, no background-location permission); the parent, student and teacher apps never ask for location.

## Findings

### M-1 (Medium) Signing out does not stop the driver's location sharing

`AuthController.logout()` and `forceUnauthenticated()` (refresh failure), and the lock screen's "sign in again" (which calls `logout`), never touch `driverTripProvider`. It is a plain `NotifierProvider` (not autoDispose) and only stops sharing in `onDispose`, so after sign-out the GPS stream, the 10 s timer and the Android location foreground service keep running until the app is killed. The trip stays open on the server for up to 3 h (parents see the bus as "waiting for signal"). Buffered points are retried with whatever token comes next: if another driver signs in on the same phone, the old trip's points go to the old trip id with the new person's token (404, kept in the buffer, still collecting).

Fix: in `logout()` and `forceUnauthenticated()`, before tokens are cleared, end the trip best-effort (`driverTripProvider.notifier.end()` while the token is still valid) and in every case stop sharing and `ref.invalidate(driverTripProvider)`. Add a widget/unit test: sign out during a trip, the location source is stopped and no further `sendPoints` call happens.

### M-2 (Medium) A forgotten End shares the driver's own movements for up to 3 hours

The trip ends only when the driver presses End, the office ends it, or after a flat 3 h. A driver who forgets (the most likely real-world failure) keeps sending positions after the route is finished: their drive home or personal errands are shown to every parent on the route and stored for 30 days. The visible notification helps, but does not stop it.

Fix (any combination): end automatically when the bus has reached the last stop or the school and stayed still for a few minutes; make the maximum the route's own round time plus a margin instead of a flat 3 h; send the driver a reminder notification when stationary; and on the server show families a position only within the round's time window.

### L-1 (Low) The fingerprint or face lock is not bound to a key, and does not notice a new fingerprint

`LocalAuthLock.unlock` calls `local_auth.authenticate(biometricOnly: true)` and the lock is a screen over the app; the refresh token is readable without it. Anyone who knows the phone PIN (a family member) can add their own fingerprint in the phone's settings and then open the app. Banking-style apps bind a Keystore/Keychain key that is invalidated on biometric enrolment change.

Fix: protect the session with a key created with "user authentication required" and invalidated by new biometric enrolment (Android `setInvalidatedByBiometricEnrollment(true)`, iOS `.biometryCurrentSet`), or at least keep an enrolment marker and, when it changes, turn the lock off and require a full sign-in.

### L-2 (Low) The lock fails open

`SecureLockPreference.read()` returns `false` on any secure-storage error, so a read failure starts the app unlocked.

Fix: on a read error treat the lock as on (or sign out), never as off.

### L-3 (Low) The recent-apps snapshot shows the app, and the lock re-arms only after 5 minutes

With the lock on, the task switcher snapshot still shows the child's bus, stop and other screens, and the lock closes again only after 5 minutes in the background.

Fix: when the lock is on, set `FLAG_SECURE` on Android and cover the window on `inactive` on iOS; consider a shorter re-lock for the driver and teacher apps.

### L-4 (Low) platform#280: `test_schemes` can be switched on in production

The variable validation accepts `test_schemes = true` for any environment; School accepts app schemes in `NODE_ENV=production` when told to. The stack already uses `var.environment != "prod" || …` guards elsewhere.

Fix: add the validation `var.environment != "prod" || !var.school_app_sign_in.test_schemes` and an `expect_failures` test.

### L-5 (Low) Retention gaps: last positions are kept forever

Points older than 30 days are deleted only when that school starts a new trip, so a school that stops tracking keeps them. Each `BusTrip` row keeps its final `lastLat/lastLng` forever, and the trip uploads also write the old `Bus.lastLat/lastLng/lastSeenAt`, which stays after the trip and is readable by `bus:read` via `GET /bus/vehicles`.

Fix: purge on a schedule (or on any read), null `BusTrip.last*` when a trip ends or its points are purged, and stop writing `Bus.last*` from trips (or clear it on trip end). Update the rules document.

### L-6 (Low) A third-party map host by default

Both the office page (`NEXT_PUBLIC_MAP_STYLE_*`) and the mobile apps (`MAP_STYLE_*`) default to `tiles.openfreemap.org`. A parent's phone fetches the tiles around the bus and its own stop, so a third party sees approximate home areas and IP addresses. The design chose a self-hosted map file.

Fix: self-host the map file (PMTiles on S3/CloudFront) before real families use it, and fail the production build if the style URL is still the default.

### Info

- I-1 Trips closed by `closeExpired` (read paths) write no `bus.trip.end` audit event, though the rules document says every end is audited.
- I-2 A route with several buses shows a parent every bus serving the child's round, not one bus (there is no bus-level assignment). Intended, but say so in the rules document.
- I-3 The first point of a trip has no speed check (no previous point). A driver can still fake plausible positions; this is inherent to phone GPS and acceptable.
- I-4 iOS: `allowBackgroundLocationUpdates` needs `UIBackgroundModes` = `location` and the location usage strings in `Info.plist` before an iPhone build.
- I-5 The claim that MapLibre 6.19.0 fixes GHSA-jrc7-96c5-q579 could not be checked from this session (advisory API not reachable); the exact pin is confirmed.
- I-6 `IDENTITY_APP_TEST_SCHEMES` in Testing is a documented accepted risk: a look-alike app on the tester's phone can start its own sign-in and, with a live Identity session in the browser, finish it without a prompt. Keep Testing accounts separate from production.

## Evidence

Read in full: `bus-trip.controller.ts`, `bus-trip.dto.ts`, `bus-trip.logic.ts`, `bus-trip.service.ts`, `bus-trip.repository.ts`, the migration, the `bus` controller/repository/service diff, the identity sign-in controller/service/env diff, `identity-cookies.ts`, `parent-scope.service.ts`, `student-scope.service.ts`, role permissions, `next.config.mjs`, `copy-map-worker.mjs`, live-map marker code, `app_lock.dart`, `app_lock_widgets.dart`, `auth_controller.dart`, `driver_trip_controller.dart`, `location_source.dart`, the driver manifest, and platform#280's Terraform diff. Tests were not run (read-only review).
