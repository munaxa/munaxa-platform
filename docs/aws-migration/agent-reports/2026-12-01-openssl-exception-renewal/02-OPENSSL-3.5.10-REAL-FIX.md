# 02. OpenSSL 3.5.10-r0: real fix in all five apps, D-SSL exception retired in the app repos

1 Dec 2026, ~18:30 to 19:25 UTC. Repo and image work only. **Nothing pinned, applied or deployed.
Testing stays off.**

## 1. Outcome

- **Alpine v3.24/main moved OpenSSL to 3.5.10-r0 on 1 Dec 2026 [V].** aports `3.24-stable`
  `main/openssl/APKBUILD`: pkgver 3.5.10, pkgrel 0. Secfixes: 3.5.10-r0 fixes CVE-2026-84785,
  -84786, -107494, -120666, -121482; 3.5.9-r2 already fixed CVE-2026-107493, -124709. So all five
  D-SSL CVEs are fixed. Builds pinning 3.5.9-r2 broke (identity#58, work#91 image checks).
- **All five app repos now pin `libssl3`/`libcrypto3` 3.5.10-r0 and the D-SSL exception is gone
  from them [V].** Every image passes the permanent gate `scan-image.sh` (Grype `--fail-on high`, no
  ignore rule) with no exception, in PR CI and in the main Testing publish runs. The publish logs
  show `libssl3 (3.5.9-r0 -> 3.5.10-r0)` and contain no D-SSL / `accepted-temporary` line.

## 2. Pull requests (squash-merged on green CI under the standing merge rule)

| Repo | PR | Merge commit |
| --- | --- | --- |
| munaxa-identity | #59 | `b409186` |
| munaxa-control | #28 | `0a60dcf` |
| munaxa-docs | #199 | `1864672` |
| munaxa-work | #92 | `7d6b2e6` |
| munaxa-school | #49 | `81ac685` |

Each PR: pins moved to 3.5.10-r0 in every Dockerfile and `verify-image.sh`; removal procedure of
report `2026-11-22-testing-temporary-openssl-acceptance` applied: deleted `scan-exception.py`,
`scan-image-testing.sh`, `verify-permanent-gate.py`, `test_scan_exception.py`,
`.github/security/dssl-testing-exception.json` and `docs/security/dssl-temporary-exception.md`;
every scan call is back on `scan-image.sh`; the CI step that tested the exception is removed.
`git grep -i 'dssl\|scan-image-testing'` finds nothing (historical launch-readiness notes in Work
excepted). docs#199: the first CI run failed one web visual test with
`page.screenshot: Protocol error (Page.captureScreenshot)` (browser harness, no app code in the
diff); one re-run passed.

## 3. New Testing images (publish-images-testing.yml, ECR eu-central-1) [V from run logs]

Permanent gate only; none of these is a D-SSL image.

| Image | Commit | Digest | Run |
| --- | --- | --- | --- |
| munaxa-identity/api | 98c5e57 | `sha256:143fd2e2c6adc866795d9aaebf0e4a5fdb836eaaa2e2d5fe1db0ebea4b62860c` | 46719671782 |
| munaxa-identity/migrate | 98c5e57 | `sha256:3ddecfc0ef5259d490ac6628d2e9244e5869ed594a329e0eeb65170e1a2ab688` | 46719671782 |
| munaxa-control/api | 0a60dcf | `sha256:2cb7a52203286a74ccde1f1a34a1a16607c85bc648cdf28cb3d5baec1b9aea7d` | 46718999919 |
| munaxa-control/migrate | 0a60dcf | `sha256:6e798a28f9f71bce3f55e8f0b14b5104110f5ce94500d9b4e36574f4fae3d299` | 46718999919 |
| munaxa-control/portal | 0a60dcf | `sha256:fc4eb9175c5c67de31bfab8b0900f0e09444e30ddd03b2f698196ac51ff21a6a` | 46718999919 |
| munaxa-docs/api | 1864672 | `sha256:6972243fa869957e21e38e7779a8c05253f885b1b950bb1ff813bd572c62769b` | 46721743934 |
| munaxa-docs/web | 1864672 | `sha256:0188dcfe92ca40c1b6f5bb8703131bb46722d927c0f96214f44f5df6ffd95024` | 46721743934 |
| munaxa-docs/migrate | 1864672 | `sha256:7c864c7308a51f52e372c2e061db241fe125808445b3837b0f109b7bc6f24a10` | 46721743934 |
| munaxa-docs/antivirus | 1864672 | `sha256:69f409fa02b69830126fe1b1f5705fced797918bc79749e32f574416cf036f4e` | 46721743934 |
| munaxa-work/api | 7d6b2e6 | `sha256:398c5ae90d54bcef0e033838520add9b1d3e5725f019f0350ae2e26be69d0ae7` | 46722857660 |
| munaxa-work/migrate | 7d6b2e6 | `sha256:65808b278463b65fd03810db0354cd3d05d802231ab7c157b33b906e316715c4` | 46722857660 |
| munaxa-work/admin | 7d6b2e6 | `sha256:1c264e92623c92e63b632fceb18224d76497446a2ca6a5724cc6a63dcf68ba90` | 46722857660 |
| munaxa-school/api | 81ac685 | `sha256:deadcb3fa2cc0ce5756eb1d192ba43a97ce2cf767a8fd6e4b0df2c3bb2638fe2` | 46719153579 |
| munaxa-school/admin | 81ac685 | `sha256:221d0556fc868646e832a46504911afe5bf614970edfe5ae411561250b1aa0fc` | 46719153579 |
| munaxa-school/migrate | 81ac685 | `sha256:75862995e47bebf8d3dd37b2b261ccc5e5cf544d623881237ab77371cec324f6` | 46719153579 |

identity `98c5e57` is a later main commit (after `b409186`, #59) and includes this change. Work main
has moved on again (`a3a80eb`, CI running); its publish will also be on 3.5.10-r0.

## 4. Not done yet: platform side [O]

`infra/aws/stack/dssl-exception.tf` and `modules/image-exception-guard` are unchanged on purpose.
Testing still pins D-SSL digests (platform#263). Retiring the platform side (move every listed digest
to `withdrawn-images.tf`, delete `dssl-exception.tf`, the guard module, `tests/test_dssl_exception.py`
and the CI line) must land together with a **Testing re-pin to the 3.5.10 images above**, otherwise
the next Testing plan refuses its own pins. That re-pin and its apply need Tamer's yes. Until then the
guard still keeps every D-SSL image out of production, and from 2026-12-08T00:00:00Z it refuses a
Testing `up` with a D-SSL digest, so the re-pin must happen before the next Testing start after 8 Dec.
