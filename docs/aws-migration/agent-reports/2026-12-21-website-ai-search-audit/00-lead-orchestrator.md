# www.munaxa.com: search and AI-answer readiness audit

Date: 21 Dec 2026 (fetched 03:24 UTC). Requested by Tamer (`/ai-ready-website-audit www.munaxa.com`).
Scope: **read-only.** Nothing on the website, Cloudflare or GitHub code was changed. Draft changes only.

Labels: **[V]** verified by an ordinary fetch, **[E]** inferred, **[U]** could not be verified, **[O]** owner decision.

## 1. What was checked

Ordinary HTTPS fetches (no crawler user-agent spoofing, no bypass) of:

| URL | Result |
| --- | --- |
| `https://munaxa.com/` | 301 to `https://www.munaxa.com/` [V] |
| `/`, `/school`, `/work`, `/docs`, `/about`, `/contact`, `/privacy`, `/terms` | 200, prerendered HTML (`x-nextjs-prerender: 1`) [V] |
| `/privacy/work-app`, `/delete-account` | 200 [V] |
| `/robots.txt`, `/sitemap.xml` | 200 [V] |
| `/ar`, `/ar/work`, `/en`, `/security`, `/llms.txt`, `/favicon.ico` | 404 [V] |

Source read: `munaxa/munaxa` main `94cef96` (`apps/web/src/app/robots.ts`, `sitemap.ts`).

## 2. What is already good [V]

- Every sampled page ships its full text, headings and FAQ answers in the first HTML response. No JavaScript is needed to read the answer.
- Each page has its own title, meta description, `index, follow`, self canonical, Open Graph image and `lang="en"`.
- JSON-LD: Organization + WebSite on `/`, SoftwareApplication + BreadcrumbList + FAQPage on each product page. The FAQ markup matches the visible FAQ text.
- Sitemap lists all 10 public pages with screenshot images. Apex redirects to www with one 301. HTTPS + HSTS preload.
- Privacy policy shows "Last updated: 20 December 2026"; legal pages name the governing law.
- Product claims are mostly qualified well (for example "Part 11-style witnessed signatures", not "Part 11 compliant"; payroll "country statutory rules are added one country at a time, once a payroll specialist has verified them").

## 3. AI crawler and snippet policy [V unless marked]

The live `robots.txt` is **not** the file in the repository. Cloudflare prepends its "Managed robots.txt" block (Cloudflare dashboard, not code), then the repo's own rules follow.

| Crawler | Purpose | Live policy |
| --- | --- | --- |
| Googlebot, Bingbot | Search (and Google AI Overviews / AI Mode, which use normal Search indexing) | Allowed |
| Google-Extended | Gemini training/grounding preference only, does not affect Google Search | Blocked |
| OAI-SearchBot | ChatGPT search results | Allowed (not named, falls under `*`) |
| ChatGPT-User | Fetches a page when a ChatGPT user asks | Allowed (not named) |
| GPTBot | OpenAI model training | Blocked |
| ClaudeBot / anthropic-ai / Claude-Web | Anthropic training | Blocked; Claude-SearchBot / Claude-User not named, so allowed |
| PerplexityBot | Perplexity search | Allowed (not named) |
| Applebot-Extended | Apple training only (Applebot itself allowed) | Blocked |
| Amazonbot, meta-externalagent, CCBot, Bytespider, others | Mostly training | Blocked |
| Baiduspider, PetalBot | **Search engines** (Baidu, Huawei Petal Search) | Blocked |
| GoogleOther | Google non-Search fetching (research, one-off crawls) | Blocked |

`Content-Signal: search=yes, ai-train=no, use=reference`; `ai-input` is not set, which Cloudflare's own comment defines as neither granting nor refusing use in AI answers.

Reading: the site **can appear in Google, Bing, ChatGPT search and Perplexity**, and **refuses model training**. That matches a "be found, don't be trained on" policy. Whether Cloudflare's separate "Block AI bots" / AI Crawl Control rules also return 403 to some search agents at the edge cannot be seen from an ordinary fetch [U]: check Cloudflare dashboard > the munaxa.com zone > AI Crawl Control.

## 4. Prioritized findings

| # | Priority | URL | Surface | Observed signal | Limitation | Proposed change (draft) | Verification |
| - | -------- | --- | ------- | --------------- | ---------- | ----------------------- | ------------ |
| 1 | High | `/`, `/school`, `/work`, `/docs` | Arabic search, Google + AI answers | No Arabic pages: `/ar` 404, no `hreflang`, all pages `lang="en"`. Site sells "Arabic and English" in Jordan/MENA. | An Arabic query ("برنامج رواتب الأردن", "نظام إدارة مدرسة") has no Arabic page to match or quote. | **[O] new content, needs owner yes.** Arabic versions of the 4 main pages at `/ar/...`, reciprocal `hreflang` (`en`, `ar`, `x-default`), `lang="ar" dir="rtl"`. Keep the word "Munaxa" in Latin letters everywhere (owner rule). | Fetch `/ar/work`: 200, `lang="ar"`, hreflang pairs both ways; URL Inspection in Search Console. |
| 2 | High | `/`, `/about`, `/work` | AI answers quoting the FAQ | Homepage FAQ "Does Munaxa work in Arabic?" answers that **Munaxa School** works fully in Arabic; `/about` says the same; `/work` says "2 Languages on every record: Arabic and English". | Answer engines read the homepage FAQ as the company-wide answer and may say Work is English-only. | Make the homepage and About answer cover all three products as they actually are (Work web + app are bilingual; state Docs plainly). | Re-read homepage FAQ text and JSON-LD `acceptedAnswer`; both say the same thing as `/work`. |
| 3 | High | `/about`, `/docs` (meta description + JSON-LD) | Snippets, AI summaries | "tamper-proof audit trail". The body correctly says the hash chain makes changes *show up* when verified. | "Tamper-proof" over-claims; a careful answer engine or auditor discounts it, and it is a promise Munaxa does not need to make. | Use "tamper-evident (hash-chained) audit trail" in descriptions, About and JSON-LD. | grep the built HTML for "tamper-proof": 0 results. |
| 4 | Medium | `/`, `/work`, `/docs`, `/school` | AI answers, snippets | Illustration panels are real text in the HTML: named people (Noor Hijazi, Lina Nasser, R. Salameh, Ms. Haddad), "Payroll run · October 342 / 342", "93% Present". No "example" label. | Extractors cannot tell a mock-up from a fact; a summary could state "Munaxa processes payroll for 342 employees". | Add a visible "Example" caption to each illustration panel, or render the panel as an image with descriptive alt text. `aria-hidden` alone does not hide text from crawlers. | Extract page text: each sample panel is preceded by "Example". |
| 5 | Medium | site-wide (`#security` links) | "Is Munaxa secure / where is data stored" questions | "Security" in the menu and "How we protect your data →" go to `/#security`, a section of the homepage. `/security` is 404. | No single citable page with specific, dated security facts; the homepage section is a feature list. | **[O] new page, needs owner yes.** `/security`: where customer data is hosted, encryption in transit/at rest, sign-in and two-step, the audit chain and how it is verified, data deletion after cancelling (once the terms are final), "last reviewed" date. Only statements that are true today. | Fetch `/security` 200, in sitemap, menu links point to it. |
| 6 | Medium | `/` (JSON-LD), footer | Knowledge panel, entity identity | `legalName: "Munaxa Corporate"`, footer "© 2026 Munaxa Corporate"; About says "a software company based in Jordan". No address or registration identifier. | Search engines and answer engines tie the entity to its legal name; a mismatch with official records weakens trust. | **[O]** Confirm the legal name matches the commercial registration exactly; if it differs or is not final, remove `legalName` until it is, then add `address` (city/country) to the Organization markup. | Rich Results Test on `/` shows Organization with the confirmed name. |
| 7 | Medium | `/work`, `/school`, `/docs` | "How much does Munaxa cost" answers | No pricing or "how buying works" text; only contact forms. | AI answers to price questions will say "contact sales" or quote competitors. | **[O]** After the owner picks prices (proposal in `2026-12-20-market-pricing-and-marketing-plan/`), add a short pricing or "how pricing works" answer to each product FAQ. | Product FAQ and JSON-LD contain the pricing answer. |
| 8 | Low | `/robots.txt` | Regional search | Cloudflare managed block disallows Baiduspider and PetalBot (search engines, not trainers) and GoogleOther. | Small for a Jordan market; only matters if Huawei-phone users (Petal Search) are a target. | **[O]** Keep or allow per owner policy. Do not relax GPTBot, ClaudeBot, Google-Extended, Applebot-Extended or CCBot (training preference). Optionally set `ai-input=yes` in Content-Signal if the owner wants AI answers to use the pages. | Re-fetch `/robots.txt`. |
| 9 | Low | `/robots.txt` | Parsers | Two separate `User-agent: *` groups (Cloudflare's, then the repo's with `Disallow: /api/`). | RFC 9309 says to merge them and Google does; some simpler parsers read only the first, which lacks `/api/`. | Either add `Disallow: /api/` in Cloudflare's custom section or accept (API returns no indexable HTML). | — |
| 10 | Low | `sitemap.xml` | Crawl freshness | No `<lastmod>`; `changefreq`/`priority` only (Google ignores both). | Search engines cannot tell which pages changed. | Add `lastModified` per page in `sitemap.ts` from the real content date (not build time). | `<lastmod>` present and stable across rebuilds. |
| 11 | Low | `/` | Image search, accessibility | Work and Docs dashboard screenshots in the hero carousel have `alt=""`; School has alt text. | Images lose context. | `alt="Munaxa Work HR dashboard"` / `"Munaxa Docs document library"`. | grep built HTML for empty alt on `/shots/`. |
| 12 | Low | `/` | Text extraction | The eyebrow "School, HR and document management software" sits inside `<h1>` as a block span; tag-stripping extractors read "softwareRun the school". | Cosmetic in summaries. | Add a space or separator between the spans, or move the eyebrow above the `h1` and keep the keyword in the title. | Extracted text shows "software. Run the school." |
| 13 | Low | `/favicon.ico` | Browsers, some crawlers | 404 (pages link `/branding/group/favicon/*.png`, which work). | Google uses the `<link rel="icon">`, so search is fine; stray 404s only. | Serve `/favicon.ico`. | 200 image. |

Not recommended: an `llms.txt` file (404 today). Google says it is not used for AI Overviews/AI Mode, and no special schema is needed for AI search; the existing prerendered text and JSON-LD already do the job.

## 5. Optional repeatable query sample [O]

Claude cannot observe Google AI Overviews or ChatGPT answers on the owner's behalf. If wanted, run these monthly by hand (signed out, same country), and write down the date, whether munaxa.com is linked, and which page:

1. `Munaxa` / `Munaxa Work` / `Munaxa School` / `Munaxa Docs`
2. `HR and payroll software Jordan`
3. `school management system Arabic English`
4. `document control software audit trail e-signature`
5. `برنامج موارد بشرية ورواتب الأردن`

A missing link in one answer is an observation, not proof of a block, and appearing once is not a stable rank.

## 6. What needs the owner

- Items 1, 5, 6, 7, 8 are owner decisions (1, 5 and 7 are new content, which by owner rule waits for a yes).
- Items 2, 3, 4, 9-13 are copy and markup fixes in `munaxa/munaxa`, safe to build when the owner says go.

Sources: [Google Search: AI features and your website](https://developers.google.com/search/docs/fundamentals/ai-optimization-guide), [OpenAI crawlers](https://developers.openai.com/api/docs/bots).
