# 01. Alpine OpenSSL 3.5.9-r2: pins moved, exception follows the version

1 Dec 2026, ~07:40 to 08:40 UTC. Repo only. Nothing pinned, applied or deployed by this thread.

## What happened [V]

- Overnight Alpine v3.24/main replaced `libssl3`/`libcrypto3` **3.5.9-r1** with **3.5.9-r2** (aports
  `3.24-stable` `main/openssl/APKBUILD`: `pkgrel=2`; secfixes 3.5.9-r2: CVE-2026-107493,
  CVE-2026-124709). Every image build pinning r1 failed (`apk: breaks: world[libcrypto3=3.5.9-r1]`),
  which blocked identity#51 (reported by the Testing thread). Last green r1 build: identity CI 03:27 UTC.
- r2 is **not** the final fix: OpenSSL 3.5.10 is still `3.5.10-dev` upstream.
- The CI scan of the first push showed that the **Grype database still reports all five accepted
  CVEs on 3.5.9-r2** (no fix version), including the two Alpine lists as fixed. A first attempt to
  narrow the exception to three CVEs therefore failed the scan and was reverted in the same PRs.

## Change (one PR per product repository, all squash-merged on green CI)

| Repo | PR | Merge commit |
| --- | --- | --- |
| munaxa-identity | #52 | `7420cdd` |
| munaxa-control | #27 | `e7a2db9` |
| munaxa-work | #85 | `2cb6db2` |
| munaxa-school | #44 | `919037e` |
| munaxa-docs | #196 | `a767cbe` |

- Dockerfiles and `verify-image.sh`: `libssl3=3.5.9-r2`, `libcrypto3=3.5.9-r2`.
- `scan-exception.py`: `ALLOWED_VERSION = "3.5.9-r2"` (r1 no longer accepted). `ALLOWED_CVES`
  unchanged (the same five owner-accepted CVEs), expiry unchanged (2026-12-08T00:00:00Z), images,
  workflows and Testing-only scope unchanged. Exception file, tests and docs follow.
- The permanent gate `scan-image.sh` is unchanged; `verify-permanent-gate.py` passes.
- Also in control, docs, work, school: pnpm override `cross-spawn` `^7.1.2`. A critical advisory
  (GHSA-ghv9-86vm-4v8m, cross-spawn 7.0.x via eslint, dev tooling) turned the `pnpm audit
  --audit-level high` step red on every branch on 1 Dec. 7.1.2 has the same dependencies; the
  lockfile was edited by hand (no packages token here) and the CI frozen-lockfile install accepted it.
- docs#196: one end-to-end job failed downloading the PostgreSQL apt signing key from
  postgresql.org (`curl: (55) ... unexpected eof`), not this change; one re-run, green.

## Impact

- Testing images built from main from now on carry 3.5.9-r2. Any new digest pinned in Testing must
  still be listed in `dssl_testing_only_image_digests` (platform), as before.
- Images already deployed in Testing are unaffected.

## Next

OpenSSL 3.5.10 in Alpine v3.24/main is still the real fix: then bump pins, confirm 0 HIGH/CRITICAL
on the permanent gate and remove the exception (file 00 §4). Recheck by 6 Dec; a further renewal
needs Tamer's yes.
