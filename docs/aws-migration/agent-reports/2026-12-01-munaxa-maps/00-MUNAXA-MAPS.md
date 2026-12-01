# Munaxa's own map: private map hosting for every app

**Date:** 1 Dec 2026 · **Thread:** "Host Munaxa's own maps" · **Owner decision:** 1 Dec 2026 18:35 UTC
("Do your recommendation for maps": one shared PMTiles map built from OpenStreetMap, in AWS storage
behind CloudFront, read by MapLibre; about US$1 to 5 a month).

**Status:** built and tested in the repositories; **nothing applied in AWS, nothing published,
nothing deployed.** AWS read-only check (root connector, 1 Dec ~19:10 UTC): no maps bucket, no
CloudFront distribution, no RDS restart-stop roles (so the bootstrap default `testing_rds_restart_stop
= false` matches what is live).

## What was built

| Piece | Where | Notes |
| --- | --- | --- |
| Private bucket, CloudFront, certificate (us-east-1), publisher role, CloudFront budget | munaxa-platform#285 `infra/aws/bootstrap/maps.tf` | Off by default (`maps_enabled`, `maps_host_enabled`): merging changes no plan. Root applies it, as every bootstrap change. No deployer gets a new permission. |
| Monthly refresh | munaxa-platform#285 `.github/workflows/maps-refresh.yml` | 2nd of each month + dispatch; PRs build and check only |
| Styles, checks, tests | munaxa-platform#285 `infra/maps/` | light/dark x English/Arabic; refuses any URL outside the map host |
| School switch | munaxa-school#50 (draft) | Office Live buses page (pmtiles protocol) and phone apps (MapLibre Native PMTiles) use `maps.munaxa.com`; labels follow language and theme |

### Real build, checked in CI (PR run, 1 Dec)

Protomaps daily build `20261201`, Jordan region: **201.5 MB**, zoom 0 to 15, bounds
34.85,29.15 to 39.35,33.40, 248,781 tiles, Amman street tile 59.8 KB, layers boundaries, buildings,
earth, landcover, landuse, places, pois, roads, water. Fonts and icons 14 MB, four styles 276 KB
(71 layers each). Nothing was uploaded.

### Security properties

- Bucket: Block Public Access, owner-enforced, SSE-S3, TLS only; read only by this distribution
  (origin access control, SigV4, `AWS:SourceArn`). No access logs (a map request names the area
  someone looked at).
- CloudFront: HTTPS only, TLS 1.2+ on `maps.munaxa.com`, GET/HEAD/OPTIONS, CORS for
  `school(.test).munaxa.com` and `work(.test).munaxa.com` only, no credentials; nosniff, HSTS,
  no-referrer.
- Publisher: GitHub OIDC, only `maps-refresh.yml` on `main` in environment `maps-publish`; may put
  objects in `tiles/`, `assets/`, `styles/` and delete only old `tiles/`; reads nothing.
- Integrity: tools pinned (go-pmtiles by module version through the Go checksum database, npm by
  lockfile, actions by SHA, basemaps-assets by commit). The map data itself is unsigned upstream;
  it is checked for shape and content before publishing (review L5, accepted).
- Clients never mix versions: each map file has an immutable name (date + hash) and is uploaded
  before the 5-minute styles that point at it; files a style still names are never deleted.

### Cost

S3 ~0.2 GB: about US$0.01/month. CloudFront: inside the always-free tier (1 TB, 10 M requests a
month) for normal use. Certificate free. CloudFront budget US$10 alerts at 50 % actual and 100 %
forecast. Expected **US$0 to 2 a month**.

## Independent security review

File [01-SECURITY-REVIEW.md](01-SECURITY-REVIEW.md): no Critical/High; 2 Medium (1 fixed, 1 not a
defect), 6 Low (4 fixed, 1 verified, 1 accepted).

## Owner steps (each needs Tamer's yes)

1. Merge munaxa-platform#285 (changes nothing in AWS).
2. Root in CloudShell: `bash supporting/maps-owner-cloudshell.sh <main commit> 1`
   (14 creates, all the map; stops on anything else; asks to type APPLY).
3. Cloudflare (DNS only): the certificate validation CNAME, and `maps` CNAME to the distribution.
4. Once the certificate is issued: the same script with `2` (one in-place change: the distribution
   answers on maps.munaxa.com).
5. GitHub environment `maps-publish` (main only) with `AWS_MAPS_PUBLISHER_ROLE_ARN` and `MAPS_BUCKET`
   from the output; dispatch "Maps refresh" for the first publish.
6. Mark munaxa-school#50 ready, merge; the bus map uses Munaxa's map from the next School re-pin.

Work's geofenced check-in can use the same styles later (`infra/maps/README.md`); nothing for Work
was built.
