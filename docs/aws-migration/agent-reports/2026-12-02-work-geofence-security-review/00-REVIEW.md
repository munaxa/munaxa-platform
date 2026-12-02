# Independent security and privacy review: Work clock-in geofence (munaxa-work#101)

- **Date:** 2 Dec 2026
- **Reviewed:** munaxa-work PR #101 "Block clock-in outside a work site's area (geofence, ADR-0084)", head `03f23f9` (first read at `ff05f65`; the only later change is a one-line `mounted` check in the Flutter home screen).
- **Owner decision being reviewed:** "Block outside the area" (2 Dec 2026, 13:28 UTC). Building beyond that decision is out of scope.
- **Mode:** read-only. Nothing changed in munaxa-work, nothing deployed, Testing stays off.
- **Labels:** [V] verified in code or by a check run here, [R] recommendation, [O] owner decision needed.

## Result

**0 Critical, 0 High, 1 Medium, 3 Low, 6 Informational.**

The server, not the phone, decides: the check runs in `attendance.record-own-punch` before anything is recorded, refuses a missing location, and fails closed on malformed numbers. Tenant isolation, authorization and the supply-chain items asked about are sound. The one Medium is about privacy: this PR turns location from optional evidence into a condition of clocking in, while stored coordinates still have no retention limit.

| ID | Severity | Title |
| --- | --- | --- |
| M-1 | Medium | Location becomes mandatory for checked staff, but stored punch coordinates still have no retention limit |
| L-1 | Low | An HR officer or HR administrator can exempt themself (mark own employment remote), and only the latest change to a site or rule is kept |
| L-2 | Low | A punch saved offline that the server later refuses is deleted from the phone without telling the person |
| L-3 | Low | The server trusts the phone's coordinates; Android mock location needs no rooted phone (ADR wording understates it) |

## What was checked and what holds [V]

**Server trust and the check itself**
- `checkPunchPlace` runs in `recordMyPunchHandler` (`self-service.use-case.ts`) after the caller's own employment is resolved and before `attendance.record-event` ingestion. A refusal returns `location_required` or `outside_work_site` and records nothing.
- Malformed input fails closed: non-finite latitude or longitude gives a `NaN` distance, `NaN <= r` is false, so the punch is refused. Ingestion then runs its own location validation on accepted punches.
- The phone's accuracy estimate can widen a circle by at most 50 m (`MAX_ACCURACY_ALLOWANCE_METRES`); negative or non-finite values count as 0.
- Only `attendance.record-own-punch` is checked. Clocks, imports and HR entries (`attendance.event.record`) are not, as ADR-0084 states. In the role catalogue (`munaxa-identity` `artifacts/work-roles.json`) only `work-hr-admin` and `work-hr-officer` hold `attendance.event.record`; `work-employee` holds only `attendance.event.record-own`. Managers hold neither.

**Tenant isolation**
- Both new tables carry `tenant_id` and call `app_protect_table`, which enables and forces row-level security with `using` and `with check` on `tenant_id = app_current_tenant()`.
- Every repository query also filters `tenant_id = transaction.tenantId` and `deleted_at is null`.
- `set-site-rule` resolves the employment through Employment's port (another tenant's id is "not found") and the site through `workSites.byId` in the same tenant. `site_id` has no foreign key, but the handler checks it and removing a site removes its rules in the same transaction.
- A partial unique index keeps one standing rule per employment. The PR adds a Postgres isolation test for both tables.

**Authorization on `attendance/work-sites`**
- All five operations (list, add, change, remove, set a person's rule) need `attendance.policy.manage`, held by HR administrator and HR officer only. No new permission, so no Identity catalogue change. Path ids use `ParseUUIDPipe`; bodies use class-validator with the same bounds the domain and the database check constraints enforce (radius 50 to 5000 m, name 1 to 120 characters, latitude and longitude on the globe).
- A dispatcher test confirms an employee cannot manage sites.

**What employees learn**
- `GET me/attendance` adds only `locationRequired: boolean`. No site name, centre, radius or rule is returned to an employee.
- Refusal messages (English and Arabic) say only "outside your work area" or "location needed", never a distance or a direction.

**Location minimisation**
- The check uses the location as the phone sent it. Only the coarsened value (4 decimal places, about 11 m, from work#96) is stored, and only on accepted punches. Refused punches store nothing. Refusals carry only a code, so coordinates do not reach logs through the error path.
- The new tables hold only places the company drew and how each person is checked, not where anyone was.

**Admin CSP change**
- `connect-src` goes from `'self'` to `'self' https://maps.munaxa.com`. Styles, glyphs, sprites and the PMTiles file are fetched by MapLibre, so `connect-src` is the right directive. `script-src`, `frame-src`, `object-src` and `base-uri` are unchanged, so a compromised map host could feed map data but not script.
- The MapLibre worker is copied from `node_modules` into `public/maplibre/` at build (git-ignored) and served from the admin's own origin, under the existing `worker-src 'self' blob:`.
- No site name is put into HTML: MapLibre draws labels on the canvas, and the page is React.

**Hand-merged `pnpm-lock.yaml` (supply chain)**
- All 25 new package entries were checked against the public npm registry: each `integrity` (sha512) in the lockfile matches the registry's `dist.integrity` for that exact version (`maplibre-gl@6.19.0`, `pmtiles@4.5.0` and 23 dependencies, including `zustand@5.1.0`, `pbf@5.2.1`, `fflate@0.8.3`).
- The `maplibre-gl@6.19.0` snapshot lists exactly the 19 dependencies its registry manifest declares, each resolved to a version inside the declared range. `pmtiles@4.5.0` depends only on `fflate`.
- The diff removes no lockfile lines and adds no `tarball:` or non-registry resolutions. Versions are pinned exactly in `apps/admin/package.json`.
- CI's frozen install is the final check. At review time, on `03f23f9`, "Product isolation" and "Standards, Architecture, Localization" passed and the other jobs were still running. On `ff05f65`, "Mobile" had failed; `03f23f9` is the fix for that.

## Findings

### M-1 (Medium): location becomes mandatory, stored coordinates still kept forever

**What:** Before this PR, location on a punch was optional evidence (work#96). With an active site, a checked employee **cannot** clock in or out without sending their location, and every accepted punch stores it (about 11 m) on the time event with no retention period. The earlier review (platform#297) left coordinate retention as follow-up work. This PR makes that gap bigger: collection is now a condition of being paid correctly, for every punch, for every checked employee.

**Why it matters:** Data minimisation and storage limitation are the controls privacy law expects for employee location (Jordan's Personal Data Protection Law, and GDPR for any EU customer). The check needs the precise reading only for an instant. Keeping about 11 m coordinates for two punches a day, indefinitely, builds a long location history of each person that is not needed for the check.

**Mitigating:** the app states clearly that the location is checked and saved (`locationChecked`). Refused punches store nothing. Coordinates are readable only with `attendance.event.read`.

**Recommendation [R][O]:** any of these is small, but each is a product choice, so it needs the owner's yes under the "ask before new features" rule:
1. For punches that passed a site check, store which site matched instead of the coordinates (the check result is the evidence), or
2. Keep coordinates but delete them after a set time, for example once the payroll period is frozen plus a dispute window, or
3. Owner accepts the current behaviour as is, recorded in ADR-0084.

Merge does not need to wait for this if the owner picks option 3 or schedules 1 or 2.

### L-1 (Low): HR can exempt themself, and change history is not kept

**What:** `attendance.set-site-rule` does not refuse the caller's own employment, so an HR officer or HR administrator who is checked can mark themself `remote`. Site and rule rows are updated in place: `updated_by` and `version` show only the last change, so "who widened this site to 5 km, or marked these 12 people remote, and when" cannot be answered afterwards. The module already refuses self-approval for corrections, so this is a gap against the module's own standard.

**Context:** the same two roles already hold `attendance.event.record` and can enter any punch unchecked, so a self-exemption gives them little extra. That is why this is Low.

**Recommendation [R]:** refuse `set-site-rule` for the caller's own employment (as corrections do), or at least write site and rule changes to a history the HR administrator can read.

### L-2 (Low): offline punches refused later disappear without notice

**What:** `PunchQueue._flush` (`apps/mobile/lib/src/app/punch_queue.dart`) removes a queued punch once the server refuses it, "a refusal does not get better by retrying", and tells nobody. With the geofence, a punch captured offline outside the area, or without location while `locationRequired` was still false in the app's last copy (for example the first site was switched on while the phone was offline), is shown as "saved offline", then refused on reconnect and silently deleted. The person believes they clocked in, and the day shows as absent.

**Recommendation [R]:** when a queued punch is refused on flush, show the refusal reason once (a banner or notification), or keep refused items in a short "not recorded" list on the clock card.

### L-3 (Low): coordinates are the phone's claim

**What:** The server can only check what the phone reports. On Android, "Select mock location app" in Developer options lets anyone with an unrooted phone report any position. ADR-0084 accepts faking as a known limit but says "a rooted phone or a mock-location app". This is accurate, but it reads as if faking takes real effort. The 50 m accuracy allowance is also the phone's claim; it is capped, so this adds at most 50 m.

**Owner context:** device attestation was scoped out. The owner was told GPS can be faked when choosing "block".

**Recommendation [R]:** state plainly in ADR-0084 and the admin help that the geofence stops honest mistakes and casual misuse, not a determined person. The cheapest further signal (Android `Position.isMocked`, recorded as evidence) would be a new feature, so it needs the owner's yes.

## Informational

- **I-1 Boundary probing:** an employee can send hand-made coordinates with their own token and learn from accept or refuse where the area ends. There is no rate limit on own punches. The person already knows where they work, so the impact is minimal.
- **I-2 Fallback:** a person held to a site that is switched off falls back to every active site, not to "refused". This is documented and deliberate (avoids lock-outs).
- **I-3 First site switches everyone on:** once the first site is active, everyone without a rule is checked, including remote staff not yet marked `remote`. This is operational, not security. The admin page should say so before the first site is switched on.
- **I-4 Concurrent rule writes:** two simultaneous first writes for one employment hit the partial unique index and return a database error instead of a clear conflict. Rare, and the data stays correct.
- **I-5 Check and record are two transactions:** a site changed between them affects one punch at most. Acceptable.
- **I-6 Map host sees viewports:** tiles requested while HR draws a site tell maps.munaxa.com (Munaxa's own CloudFront) which area was viewed. No identity or cookie is sent with these requests.

## Not covered

- Mobile code was read, not run (no Flutter SDK here). No live requests: Testing is off.
