# Addendum: www.munaxa.com errors (Cloudflare 1102) fixed

Date: 21 Dec 2026. Found during the enhancement review; owner chose "Yes, merge and check it" at 07:19 UTC.

- **Problem [V]:** from about 07:00 UTC, roughly 1 in 4 requests failed with Cloudflare `error code: 1102` (Worker over its CPU limit) or a plain `500`. 8 of 30 requests to `/school` failed, and every page failed at least once. Responses showed `x-nextjs-prerender: 1` with `x-nextjs-cache: MISS`, because `open-next.config.ts` set no incremental cache and OpenNext re-rendered each prerendered page on every request.
- **Fix:** [munaxa/munaxa#280](https://github.com/munaxa/munaxa/pull/280), merged as `f9264dc`. It sets `staticAssetsIncrementalCache` with `enableCacheInterception: true`, and `cf:build` now runs `opennextjs-cloudflare populateCache local` so the cache files ship with the static assets. No binding, secret or Cloudflare setting changed.
- **Tested before merge [V]:** a local `wrangler dev` build returned 200 with `x-opennext-cache: HIT` on 6 pages.
- **After deploy [V]:** the deploy workflow succeeded. Live responses show `x-opennext-cache: HIT`, and 240 requests over 8 pages returned 240 × 200 with no 1102 and no 500.
- Before-and-after pictures and a new home-page concept are in the project files (`designs/2026-12-21-website-enhanced/`, `designs/2026-12-21-website-new-home-concept/`). Building them waits for the owner's picks.
