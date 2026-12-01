# Independent security review: munaxa-platform#285 and munaxa-school#50

Reviewer: a separate Claude agent given the code only (read-only; no push, no AWS). It ran
`terraform test` (33/33) and `npm test` (5/5) and checked every lockfile integrity hash against npm
(all match). Fixes: platform `claude/project-thread-vqq4ob` second commit, school second commit.

| ID | Severity | Finding | Outcome |
| --- | --- | --- | --- |
| M1 | Medium | No cost-abuse limit: anyone can download the map file directly (CORS only limits browsers); no WAF, alarm or logs | **Mitigated:** CloudFront-only budget US$10 (50 % actual, 100 % forecast alerts), tested. A WAF rate rule costs more per month than the map; the owner can add one, or move to CloudFront's flat-rate free plan, if the alert ever fires. Normal use stays in the 1 TB free tier. |
| M2 | Medium | Arabic labels would render unshaped on the web without the RTL plugin | **Not a defect:** maplibre-gl 6.19.0 draws right-to-left text itself; its own types mark `setRTLTextPlugin` deprecated ("Right-to-left text is drawn without a plugin"). |
| L1 | Low | Publisher could read objects and delete styles/fonts | **Fixed:** PutObject on the three prefixes, DeleteObject on `tiles/*` only, no GetObject (test updated). |
| L2 | Low | Old-file removal did not read the styles | **Fixed:** every map file the published styles name is kept, whatever its age. |
| L3 | Low | `${{ }}` values expanded inline in a script | **Fixed:** passed through `env:`. |
| L4 | Low | New action pins unverified | **Verified:** `git ls-remote` shows setup-node v6.5.0 = 2499707…, setup-go v6.5.0 = 924ae3a…, the pinned SHAs. |
| L5 | Low | Upstream map data unsigned | **Accepted:** data only, never code; size, `pmtiles verify`, bounds, layers and an Amman tile are checked first. |
| L6 | Low | Stops and the past path could vanish after a theme/language switch (`setStyle` diff) | **Fixed:** `setStyle(url, { diff: false })`, so `style.load` re-adds them. |

No finding: OIDC trust (aud, immutable-id subject + environment, ref main, job_workflow_ref; a PR
branch is refused), deployer isolation (no CloudFront action; S3 by `munaxa-<env>-*` only; role path
denied to deployers), bucket/OAC/TLS, CORS and headers, workflow triggers and public logs, object
naming and caching, CSP (only the map origin added, OpenFreeMap removed), privacy (no third-party map
URL left; no access logs). Mobile PMTiles support confirmed: maplibre_gl 0.28.1 bundles MapLibre
Android 13.7.1 and iOS 7.0.0.
