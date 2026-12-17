# Image builds red: busybox pin withdrawn, Node 22.23.5 CVEs, vite critical (17 Dec 2026)

Thread: "Fix failing Work server image build". Owner asked when the red build would be fixed.
No deployment; Testing stays off. Labels: [V] verified, [R] recommended, [O] owner action.

## What broke [V]

1. **busybox pin withdrawn.** Since 16 Dec 22:39 UTC the munaxa-work CI job "Images (api, migrate, admin)"
   failed at `apk add busybox=1.37.0-r32 ...` with "unable to select packages". Alpine keeps only the newest
   build in a branch; aports `3.24-stable` `main/busybox/APKBUILD` is now `pkgrel=34`, so r32 is gone.
   Secfixes: r32 CVE-2026-140044 (our 2 Dec fix), r33 CVE-2026-38754, r34 CVE-2026-38753.
   Identity, Control and School pin the same version (they had not built since, so not yet red).
2. **Node 22.23.5 HIGH CVEs.** Once the build got past apk, the Grype scan failed on CVE-2026-143941,
   -143942, -143943, -143948 (HIGH) in Node 22.23.5 (`/usr/local/bin/node`), fixed in 22.24.0.
   All five apps used the 11 Nov base `node:22-alpine@sha256:1314fb30...` (Node 22.23.5).
3. **vite critical.** `pnpm audit --audit-level high` failed in Identity, Control, School (and would in Docs)
   on GHSA-p4f5-76q4-ffq7 (vite >=7.0.0 <7.3.8). Work and Platform were already on 7.3.8 (platform#487).

## Fix [V]

- busybox, busybox-binsh, ssl_client pinned to **1.37.0-r34** (Dockerfiles + `.github/scripts/verify-image.sh`),
  exact pin and post-install check kept. CVE-2026-140044 stays fixed and two more busybox CVEs are fixed.
- Base moved to **`node:22-alpine3.24@sha256:c61d3350ca158f233d0089b94230c2225bbad04cf25d7c7b9f7dd1a113ff8a75`**
  (Node 22.24.0, Alpine 3.24.4, published 9 Dec 2026; digest read from Docker Hub). The `alpine3.24` tag is
  used on purpose: plain `node:22-alpine` now points to Alpine 3.25.1, where the zlib/OpenSSL/busybox pins
  would not apply. zlib 1.4-r0 and OpenSSL 3.5.10-r0 are still current in 3.24-stable.
- vite **7.3.8** (package.json + lockfile; same dependency list as 7.3.7, as in platform#487).

| Repo | PR | busybox | Node base | vite | State |
|---|---|---|---|---|---|
| munaxa-work | #183 | yes | yes | already 7.3.8 | MERGED ae0688f, all checks green (after catching up with #182) |
| munaxa-identity | #83 | yes | yes | yes | MERGED 19635bc, all checks green |
| munaxa-control | #30 | yes | yes | yes | MERGED f32c5d7, all checks green |
| munaxa-school | #64 | yes | yes | yes | MERGED 2229eb0, all checks green |
| munaxa-docs | #202 | n/a (FROM scratch) | yes | yes | OPEN: api/web/migrate clean; blocked by the dev antivirus image (below) |

How the version was found: the session cannot reach dl-cdn.alpinelinux.org (proxy 403), so the current
build was read from the Alpine aports GitHub mirror (`raw.githubusercontent.com/alpinelinux/aports/3.24-stable`)
and confirmed by the CI image build.

## Effect

- Nothing deployed; Testing images are unchanged until the next owner-approved Testing start.
- Next Testing start picks up the new images automatically through the usual publish runs.
- [R] Exact package pins will break again whenever Alpine replaces a build; that is intended (loud failure,
  no silent change). The fix each time is the same: read the new pkgrel and secfixes and move the pin.

## Still open: Docs development antivirus image [V] [O]

docs#202 cannot merge yet. Its "Container images" check fails on the **development antivirus image**
(`infra/antivirus`, Ubuntu noble 24.04), which this change does not touch: Grype reports CVE-2026-150246 (HIGH)
in `login` and `passwd` 1:4.13+dfsg1-4ubuntu3.4, and Ubuntu has **no fixed package yet**. Docs `main` has not
built since 3 Dec, so it is red there too. Not urgent: Docs has no pending code waiting on it.
Options: (a) wait for Ubuntu's fix; the Dockerfile runs `apt-get upgrade`, so a re-run of docs#202 picks it up
[R]; (b) a dated exception in `.grype.yaml`, which needs the owner's approval. PR comment:
https://github.com/munaxa/munaxa-docs/pull/202#issuecomment-7798910425
