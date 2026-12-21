# www.munaxa.com: crawl and index audit (robots.txt, sitemap, indexing signals)

Date: 21 Dec 2026, fetched 03:45 UTC. Requested by Tamer (`/crawl-index-audit`; no URL given, so the public website www.munaxa.com was audited, following on from [the AI-readiness audit](../2026-12-21-website-ai-search-audit/00-lead-orchestrator.md)).
Scope: **read-only**, ordinary fetches, no crawler spoofing. Nothing on the website, Cloudflare or in code was changed. Source compared: `munaxa/munaxa` main (`apps/web/src/app`).

Labels: **[V]** verified by fetch, **[E]** inferred, **[U]** unknown, **[O]** owner action.

**Google indexing itself is [U] unknown:** no Search Console URL Inspection data was supplied. Sitemap inclusion and `index, follow` show the pages are *eligible*, not that they are indexed.

## 1. Hosts and protocols [V]

| Request | Result | Expected |
| --- | --- | --- |
| `https://munaxa.com/` | 301 to `https://www.munaxa.com/` | OK |
| `http://munaxa.com/` | 301 to `https://www.munaxa.com/` | OK |
| `https://www.munaxa.com/` | 200 | OK |
| **`http://www.munaxa.com/`** (and `/work`) | **200, full page over plain HTTP, no redirect** | 301 to `https://www.munaxa.com/...` |
| `https://www.munaxa.com/work/` | 308 to `/work` | OK (one trailing-slash form) |
| `https://www.munaxa.com/?utm_source=x` | 200, canonical `https://www.munaxa.com` | OK |
| `https://www.munaxa.com/index.html`, `/WORK`, `/no-such-page` | 404 with `noindex` | OK (real 404, no soft 404) |
| `https://munaxa.com/sitemap.xml` | 301 to www sitemap | OK |
| `https://munaxa.com/robots.txt` | **200** (Cloudflare managed block only, no `Sitemap:` line, no `/api/` rule) | Fine: every page on the apex 301s to www, so this file governs nothing indexable |

HSTS header `max-age=63072000; includeSubDomains; preload` is sent, but browsers ignore HSTS received over plain HTTP, and hstspreload.org reports munaxa.com as **not on the preload list** (status `unknown`).

## 2. robots.txt for www.munaxa.com [V]

Cloudflare "Managed robots.txt" (dashboard, not repo) is prepended to the repo's `robots.ts` output:

- Googlebot and Bingbot match only `User-agent: *` groups: `Allow: /` and `Disallow: /api/`. **All public pages are crawlable.** RFC 9309 merges the two `*` groups; Google does.
- Training bots (GPTBot, ClaudeBot, Google-Extended, Applebot-Extended, CCBot, ...) are `Disallow: /`. Search agents OAI-SearchBot, PerplexityBot are not named, so allowed.
- Baiduspider and PetalBot (search engines) are blocked. Owner policy call, see the AI-readiness audit item 8.
- `Sitemap: https://www.munaxa.com/sitemap.xml` declared.

## 3. Every sitemap URL checked (10 of 10) [V]

| URL | Status | X-Robots-Tag | meta robots | Canonical | In sitemap |
| --- | --- | --- | --- | --- | --- |
| `/` | 200 | none | index, follow | `https://www.munaxa.com` | yes (`.../`) |
| `/school` | 200 | none | index, follow | self | yes |
| `/work` | 200 | none | index, follow | self | yes |
| `/docs` | 200 | none | index, follow | self | yes |
| `/about` | 200 | none | index, follow | self | yes |
| `/contact` | 200 | none | index, follow | self | yes |
| `/privacy` | 200 | none | index, follow | self | yes |
| `/privacy/work-app` | 200 | none | index, follow | self | yes |
| `/terms` | 200 | none | index, follow | self | yes |
| `/delete-account` | 200 | none | index, follow | self | yes |

No blocked, redirected, noindex, non-canonical or non-200 entries. The repo has exactly these 10 routes, so nothing public is missing from the sitemap. Sitemap images (`/og/munaxa.png`, 3 `/shots/*.png`) all 200. The sitemap has no `<lastmod>`.

## 4. Other munaxa.com hosts [V, small sample]

`school.`, `work.`, `docs.`, `id.`, `control.` did not answer from here (Testing is switched off). `maps.munaxa.com/` returns 403 at the root (tile store, nothing to index). `sync.munaxa.com` returns Cloudflare 530 (origin off). None of these is in the sitemap or linked as a crawlable page. [E] When the apps go live, their sign-in hosts should send `X-Robots-Tag: noindex` so only www.munaxa.com is indexed. The sign-in itself keeps them private. Do not rely on robots.txt for that.

## 5. Findings

| URL | Observed evidence | Expected state | Priority | Proposed fix (draft) | Verification |
| --- | --- | --- | --- | --- | --- |
| `http://www.munaxa.com/*` | 200 over plain HTTP for every page | 301 to the `https://` URL | **High** (security and duplicate host) | **[O]** Cloudflare dashboard > munaxa.com > SSL/TLS > Edge Certificates > **Always Use HTTPS: On**. The canonical tags already point to https, so Google should not be harmed meanwhile [E]. | `curl -sI http://www.munaxa.com/work` returns `301` with `location: https://www.munaxa.com/work` |
| `munaxa.com` HSTS | Header says `preload`, domain not on the preload list | Either preloaded, or no `preload` claim | Low | **[O]** After the redirect is on and every subdomain works on HTTPS, submit at hstspreload.org, or drop `preload` from the header. `includeSubDomains` already applies to all subdomains, so check each one first. | hstspreload.org status `pending` or `preloaded` |
| `/sitemap.xml` | No `<lastmod>` | `<lastmod>` with the real content-change date | Low | In `apps/web/src/app/sitemap.ts`, add `lastModified` per page from a fixed date in code (for example the date the page text last changed), not the build time | `<lastmod>` present and unchanged between two rebuilds with no content change |
| `/robots.txt` | Two `User-agent: *` groups (Cloudflare + repo) | One group, or accepted | Low | Accept (Google merges them), or add `Disallow: /api/` in Cloudflare's custom robots section too | Re-fetch `/robots.txt` |
| `/` | Canonical `https://www.munaxa.com`, sitemap `https://www.munaxa.com/` | Same string | Info | None needed: both are the same root URL. Optional: set the canonical to `https://www.munaxa.com/` to match exactly | — |
| app hosts (later) | Not reachable now | Not indexed when live | Info, at launch | `X-Robots-Tag: noindex` on school., work., docs., id., control. | `curl -sI` on each host shows the header |

## 6. To confirm indexing [O]

Google indexing cannot be seen from here. In Google Search Console (Domain property `munaxa.com`): submit `https://www.munaxa.com/sitemap.xml`, then use URL Inspection on `/`, `/work`, `/school`, `/docs`, and note "Google-selected canonical" and "Last crawl". Re-check on **4 Jan 2027**. Paste the results into the thread for a comparison.

Sources: [Google robots.txt introduction](https://developers.google.com/search/docs/crawling-indexing/robots/intro), [Build and submit a sitemap](https://developers.google.com/search/docs/crawling-indexing/sitemaps/build-sitemap).
