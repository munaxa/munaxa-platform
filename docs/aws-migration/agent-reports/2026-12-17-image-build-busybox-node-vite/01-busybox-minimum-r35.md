# Addendum 01: busybox withdrawn again, now pinned as a minimum (17-18 Dec 2026)

Coordinator relayed (17 Dec 23:08 UTC): image builds red again (work#185, control#31 Images checks, ~22:18 UTC).
Owner chose "Merge now, fix build apart" for work#185, so this fix is separate. Nothing deployed; Testing off.

## Cause [V]
Alpine replaced busybox 1.37.0-r34 with **1.37.0-r35** in v3.24/main (aports `3.24-stable` `main/busybox/APKBUILD`
`pkgrel=35`). The exact `=1.37.0-r34` pin stopped resolving, the same failure as 16 Dec with r32. The "only r31"
in the error is the version already in the base image, not what the mirror offers.
r35 secfixes: CVE-2025-60876, CVE-2026-124747, CVE-2026-38755 (on top of r32 CVE-2026-140044, r33 -38754, r34 -38753).

## Fix [V]
busybox, busybox-binsh, ssl_client are now a **minimum**: `apk add 'busybox>=1.37.0-r35' ...` and a check in the
same RUN (`apk version -t`) that fails the build if the installed build is older than r35. `verify-image.sh`
(already a `>=` check) now requires r35. zlib 1.4-r0 and OpenSSL 3.5.10-r0 stay exact (still current).

Why a minimum: two breaks in two days with exact pins, each needing a code change. A minimum keeps the CVE
guarantee (never older than r35) and takes Alpine's later security rebuilds without breaking. Trade-off [R]: two
builds of the same commit can carry different busybox builds (always r35 or later); running images are still
identified by their ECR digest.

| Repo | PR | State |
|---|---|---|
| munaxa-identity | #84 | MERGED 3760818 |
| munaxa-control | #32 | MERGED 091808e |
| munaxa-work | #186 | MERGED a71aa42 |
| munaxa-school | #65 | MERGED 12ae130 |
| munaxa-docs | none | no busybox (FROM scratch); docs#202 still waits on Ubuntu's login/passwd fix |
