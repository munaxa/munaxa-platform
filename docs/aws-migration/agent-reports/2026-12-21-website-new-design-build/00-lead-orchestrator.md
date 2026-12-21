# Website new design: build (21 Dec 2026)

Owner ask (thread "/lovable:build", 21 Dec 2026): review www.munaxa.com, suggest a better design,
then build it. The owner reviewed every page as pictures, asked for changes, and said **"Approved"**
at 13:19 Amman. This report covers the build. Earlier reports from the same thread:
[enhancement review](../2026-12-21-website-enhancement-review/),
[offer and copy review](../2026-12-21-website-offer-copy-review/).

## What changed [V]

Code: munaxa/munaxa#281 (`apps/web`, Next.js on Cloudflare Workers via OpenNext, deploys on push to main).

| Page | Now |
| --- | --- |
| Home `/` | "Three products. Pick the one you need." Three separate bands (Work, School, Docs), each with its own colours, a fresh office screen and (Work, School) a phone screen. Security tiles, FAQ. FAQ fixed: all three products work in Arabic and English. |
| `/work` | Standalone page, own header (Munaxa Work logo, Features, Payslip, Apps, Security, FAQ). Headline "Run payroll in Jordan, Social Security and income tax included." Sample payslip for Sally: basic 2,430, SSC 182.250, tax 77.000, provident fund 48.600, net 2,122.150. Performance and Training removed. |
| `/school` | Standalone page, families section with the parent bus screen on Munaxa's own map tiles (maps.munaxa.com), apps section. |
| `/docs` | Standalone page, audit log section, "tamper-evident" wording. |
| About, Contact, Privacy, Terms, Delete account, Work app privacy | Same dark header and footer; About copy: Work first, Arabic covers all three products. |

Owner rules applied: no Sign in link, no gradient text, no WhatsApp, no "made for Jordan" wording,
examples use employee Sally on 2,430 JOD. All screens use made-up data (no real customer or employee data).

## Checks [V]

- `pnpm lint`, `pnpm typecheck`, prettier: pass locally; CI on the PR.
- `pnpm cf:build` + `wrangler dev`: 10 pages + sitemap return 200; desktop 1440 px and phone 390 px
  screenshots of 7 pages: no horizontal scroll, no console errors, no failed requests.

## Live [V]

munaxa/munaxa#281 merged as b90351b (21 Dec 2026, CI green). "Deploy Cloudflare" for b90351b succeeded.
On www.munaxa.com all 10 pages return 200 with the new content (home "Pick the one you need", /work
"Run payroll in Jordan" and 2,122.150, /docs "tamper-evident"); /work answered 40 of 40 requests with 200.

## Still open [O]

- Cloudflare: turn on SSL/TLS > Edge Certificates > Always Use HTTPS (http://www still served without redirect).
- School admin bug found while taking screens: "vs yesterday" shows long decimals (e.g. 0.40000000000000057%).
  Not fixed; waits for owner yes.
