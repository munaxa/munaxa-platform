# Why Work looked empty in Testing (2 Dec 2026)

Owner question, 08:18 UTC, with screenshots: "Why the work is empty?"

## What the live Testing logs showed (work-api, CloudWatch `/munaxa/nonprod/work-api`)

| Screen | What happened | Cause | Status |
|---|---|---|---|
| Dashboard, people, attendance, payroll lists | empty | The Work demo company had never been loaded into Testing. | Loaded by the "Load Work demo data in Testing" thread (report PR platform#296). |
| My attendance, my leave, my payslips | 403 on `/api/v1/me/*` from about 07:54 UTC | The signed-in owner account is not an employee of that Work company, so the self-service pages have nothing to show. | Expected behaviour; not a defect. |
| Roles and access: "isn't responding" | 400 on `GET /api/v1/identity/members?page=1&pageSize=25` (08:05, 08:16, 08:18 UTC) | **Bug.** `PageQuery` used `@IsInt()` on query values, which arrive as text; the global `ValidationPipe` has no implicit conversion, so every paged request was refused. The route test called it without a query string, so CI stayed green. | Fixed in munaxa-work#94. |

The owner's plan edit in Control (about 07:56 and 08:08 UTC) did not cause any of these: the 403s started before it and the Work entitlement reads all answered 200.

## Fix

- munaxa-work#94, squash-merged `1d6ea3a`: `@Type(() => Number)` on `PageQuery.page`, `PageQuery.pageSize` and `SearchQuery.limit`; new route test with `?page=1&pageSize=25`.
- The PR's image scan found a new HIGH, CVE-2026-140044, in BusyBox 1.37.0-r31 (busybox, busybox-binsh, ssl_client) from the pinned `node:22-alpine` base. Fixed in the same PR the same way as the OpenSSL and zlib fixes: exact `1.37.0-r32` in all four Work Dockerfiles, checked by `.github/scripts/verify-image.sh`. Other products' images will meet the same finding on their next build.
- Images published by run 46848936792 (tags `testing-1d6ea3a`):
  - api `sha256:a3521d8b08c7ee124046b65ff74fc656d84adadef039f23f6b5090eae116b217`
  - admin `sha256:2be2cee8bf31f5d8e968828b621e9175384a3752c96bef9ed43bd4a35289b511`
  - migrate `sha256:cd2624eb76c7fe67c191380bc4e54d2a773bd694ea1b13d76b4f4e767f94ff1a`

## Testing re-pin

This PR pins those three digests (`nonprod.tfvars`, Stage E manifest, task guard). Work alone would be 4 task definitions; with the BusyBox pins below the plan is 16. No new Work database migration.

The stack apply runs with `services_enabled = false`, so it is applied while Testing is down (the session's own `up` refuses anything but its switches). It therefore reaches Testing at the next start after the owner's approval click.

## Same PR: BusyBox fix for the other products (added 09:30 UTC)

The busybox fix thread (report folder `2026-12-02-busybox-cve-2026-140044`, platform#301) published clean images whose only change is BusyBox 1.37.0-r32. They are pinned here too, so one apply click covers both:

- Identity api `751848b3…`, migrate `27b51292…` at 4d53e0a (run 46849002714)
- Control api `4e128f56…`, migrate `31439e48…`, portal `df1f4f9d…` at 0aec28d (run 46849549362)
- School api `0d444c32…`, migrate `5eea75b0…`, admin (-nonprod) `a66d99b2…` at 54b2752 (run 46849188540)
- Docs unchanged.

Expected plan: 16 task definitions replaced, no create, no destroy.
