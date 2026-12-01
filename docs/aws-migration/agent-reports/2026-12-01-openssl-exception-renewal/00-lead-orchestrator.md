# 00. OpenSSL: D-SSL Testing-only exception renewed to 8 Dec, five Testing images rebuilt from latest main

Thread "Fix OpenSSL issue in Testing images" (30 Nov 2026 22:17 UTC to 1 Dec 2026 ~04:10 UTC).
Repo and image work only. **Nothing pinned, applied or deployed. Testing stays off.**

## 1. Outcome

- **A real fix is not possible yet [V].** OpenSSL 3.5.10, which fixes all five accepted CVEs, is
  still under development upstream: `openssl/openssl` branch `openssl-3.5` `VERSION.dat` reads
  `3.5.10` with `PRE_RELEASE_TAG=dev`, and its NEWS says "3.5.10 [under development]" (read 30 Nov
  ~22:25 UTC and 1 Dec ~03:18 UTC). Alpine aports `3.24-stable` and `3.23-stable`
  `main/openssl/APKBUILD` are still `3.5.9-r1`. Edge (`master`) has `3.5.9-r2`, whose secfixes list
  only CVE-2026-107493 and CVE-2026-124709 (2 of the 5), so moving to edge packages would still need
  the exception and would mix edge packages into a stable base.
- **Owner decision [V]:** Tamer, 1 Dec 2026 03:17 UTC, decision card "Renew the Testing-only OpenSSL
  exception, since no patched OpenSSL exists yet?": **"Renew to 8 Dec, then rebuild"** (recommended
  option). The other options were 15 Dec, or let it expire.
- The exception D-SSL-2026-11 expired as designed at 2026-12-01T00:00:00Z (fail closed) before the
  answer arrived; it is now renewed to **2026-12-08T00:00:00Z**. Same five CVEs
  (CVE-2026-107493, -107494, -121482, -124709, -84786), same packages (`libssl3`/`libcrypto3`
  3.5.9-r1, apk), same images and workflows, Testing only, never production.
- **All five products' Testing images were rebuilt from latest main** (includes 30 Nov merges: one
  account for all apps, Work redesign, Work demo data). Every publish run is green and every image
  passed the scan as the permanent gate plus the exact 10 accepted findings only.

## 2. Pull requests (all squash-merged on green CI under the standing merge rule)

| Repo | PR | Merge commit | Changes |
| --- | --- | --- | --- |
| munaxa-identity | #50 | `5090b68` | `HARD_EXPIRY` in `scan-exception.py`, `expires_utc` + renewal note in `.github/security/dssl-testing-exception.json`, tests, comments, `docs/security/dssl-temporary-exception.md` |
| munaxa-control | #26 | `4bdcf7a` | same |
| munaxa-docs | #195 | `12b6e07` | same |
| munaxa-work | #84 | `ba47826` | same |
| munaxa-school | #43 | `46940f2` | same |
| munaxa-platform | #261 | `32f79e1` | `dssl-exception.tf` expiry, `modules/image-exception-guard` hard cutoff (variables.tf validation) and tests, `nonprod.tfvars` comment, `tests/test_dssl_exception.py` |

Not changed: the permanent gate `scan-image.sh` (sha256 `68c9f23c…`, `verify-permanent-gate.py`
passes in every product repo), the CVE list, the package/version list, the image and workflow
lists, the production exclusions P-1/P-2 and the E-1 Testing-up refusal (now from 8 Dec).

Local checks before push: `test_scan_exception.py` OK in all five repos; `test_dssl_exception.py`
OK; guard module `terraform test` 13 passed, 0 failed (Terraform 1.16.5). First CI round failed
Prettier on the reformatted JSON in identity/control/work/school; fixed by keeping the original
layout (only the two changed values), re-checked with Prettier 3.4.2.

## 3. New Testing images (publish-images-testing.yml, ECR eu-central-1) [V from run logs]

| Image | Tag | Digest | Run |
| --- | --- | --- | --- |
| munaxa-identity/api | testing-5090b68 | `sha256:18ce1b79873d2afe7db76eed590d805a7459db848c08fee38a59b6a68ce5ac6b` | 46568986444 |
| munaxa-identity/migrate | testing-5090b68 | `sha256:427c9c7996a11e039c4acbf77ea6d273755496362eeed854740e15807dcaceb4` | 46568986444 |
| munaxa-control/api | testing-4bdcf7a | `sha256:e1371aeba6c5a3c06fc8845a827bd699acc40af7a893daba70f31b14b0202fd0` | 46569391140 |
| munaxa-control/migrate | testing-4bdcf7a | `sha256:ce0cbec22cdefc8d715bb68be3bb6b17da4c4fd7107371a00cc604c92ab1e05d` | 46569391140 |
| munaxa-control/portal | testing-4bdcf7a | `sha256:8f5b8d26169840773405ac02e7e45d4e9708d523b0c7e0d9b84d3b0aa3e89029` | 46569391140 |
| munaxa-docs/api | testing-12b6e07 | `sha256:5ca41c5687760564e2476fa2d78a88fd8b12d06859bc8e007d9bf02871661411` | 46570276938 |
| munaxa-docs/web | testing-12b6e07 | `sha256:1ef0a9ec86e53a9e01e6c0423289f32c51db3689929c4278eef77e04634f87ad` | 46570276938 |
| munaxa-docs/migrate | testing-12b6e07 | `sha256:0b224ce02da77fecc58639632b00ea788d72e9150a09d610f1c78ddbcfc59ba6` | 46570276938 |
| munaxa-docs/antivirus | testing-12b6e07 | `sha256:8366e26c56e36f07dfa00e94d84f04360dc9aceffb71a0e7de4e97fbff6e3911` (Ubuntu, permanent gate only) | 46570276938 |
| munaxa-work/api | testing-ba47826 | `sha256:88c78d11338044492b2801bf82e70747e61b41dc8ff086c02f217aa241b008b5` | 46571287700 |
| munaxa-work/migrate | testing-ba47826 | `sha256:78cbb75055223d44725aa17b24bde7ed36d8019f86087b2489c6c646b03c8635` | 46571287700 |
| munaxa-work/admin | testing-ba47826 | `sha256:6f4bee3aa3b90cb8fafe78d10fe72e24e2a9f9a2dfe1c3f3806d331d61d06f09` | 46571287700 |
| munaxa-school/api | testing-46940f2 | `sha256:529b43a168d84f26c59e25a1d29fa465e4cd898a0aefcbcda1cd2119a117d9a2` | 46569731163 |
| munaxa-school/admin | testing-46940f2 | `sha256:a2e82f6e57ce7b68ee071849a8d4b67c16221fa76d117ba8b3725b8c87bfede4` | 46569731163 |
| munaxa-school/migrate | testing-46940f2 | `sha256:a41c55e467ae26e795bdecf778692e3b7d4bf7a6532ec72b43ca8b28e19d13a3` | 46569731163 |

The run logs show `"decision": "accepted-temporary-testing-only"` 14 times (every Alpine image above,
exact accepted findings only). ECR cross-check through the AWS connector was **not done [U]**: the
connector asked to sign in again at ~04:05 UTC. The digests above come from the push step logs.

## 4. Next steps

1. **[O] To use these images in Testing:** a pin PR (envs/nonprod.tfvars images + every digest above
   added to `dssl_testing_only_image_digests`) and an apply, with Tamer's yes. Not done: Testing is
   off and stays off until Tamer asks. A Testing `up` after 2026-12-08T00:00:00Z is refused again.
2. **[C] When OpenSSL 3.5.10 lands in Alpine v3.24/main:** bump `libssl3`/`libcrypto3` in every
   Dockerfile (5 repos), confirm the permanent gate passes with 0 HIGH/CRITICAL, then run the removal
   procedure (report `2026-11-22-testing-temporary-openssl-acceptance/01-DSSL-EXCEPTION.md` §7) and
   re-publish. Check upstream and aports again on or before 6 Dec.
3. If 3.5.10 is still not in Alpine stable by ~6 Dec, Tamer decides again (renew again or let it
   expire). No further renewal without his yes.
