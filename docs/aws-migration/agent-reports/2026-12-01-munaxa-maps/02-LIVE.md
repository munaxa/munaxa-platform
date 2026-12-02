# Munaxa's own map: live (addendum, 2 Dec 2026)

Follows [00-MUNAXA-MAPS.md](00-MUNAXA-MAPS.md). Every step below was run or approved by the owner.

| When (UTC) | Step | Result |
|---|---|---|
| 1 Dec 19:42 | platform#285 merged (cfdc2d6), owner card "Merge and start AWS setup" | Code on main, nothing in AWS |
| 1 Dec 20:41 | Step 1, owner in root CloudShell (`supporting/maps-owner-cloudshell.sh <sha> 1`) | 14 created; post-apply plan clean. Bucket `munaxa-shared-maps-229251310592`, publisher role `munaxa-shared/bootstrap/munaxa-platform-maps-publisher`, distribution `df8hawlxr6jfd.cloudfront.net`, certificate pending validation |
| 1 Dec evening | Owner added 2 Cloudflare records: certificate validation CNAME and `maps` CNAME to the distribution | |
| 1 Dec 21:12 | platform#289 merged (03bccff), owner card | Maps on by default; workflow names the publisher role and bucket (environment variables API not reachable from the agent) |
| 2 Dec 06:06 | Step 2, first run | Stopped safely on "drift reported": AWS had updated status fields on the new map resources (certificate issued, distribution deployed) |
| 2 Dec 06:11 | Step 2 rerun with the script fix (platform#293: drift allowed only on the map's own resources) | 0 added, 1 changed (distribution serves maps.munaxa.com), 0 destroyed; certificate ISSUED; post-apply plan clean |
| 2 Dec 06:15 | First publish, Maps refresh run 46822862501 (dispatch on main) | Build and publish jobs green; `tiles/munaxa-20261201-109638f835b8.pmtiles` (Protomaps build 20261201, Jordan), fonts, icons and 4 styles uploaded via OIDC |

The map refreshes itself on the 2nd of each month at 03:17 UTC.

## Still open

- school#50 (School bus maps use maps.munaxa.com): ready, up to date with main, waits for the owner's merge; live in Testing with the next School update.
- Not verified from the agent sandbox: an HTTPS fetch of maps.munaxa.com (the sandbox proxy blocks it), and an S3 listing (AWS connector needed a new sign-in). Evidence is the publish job log. Owner check: https://maps.munaxa.com/styles/light-en.json returns JSON.
