# www.munaxa.com: what we can enhance (speed, phone view, accessibility, form safety, content vs the real apps)

Date: 21 Dec 2026, checked 06:10 to 06:40 UTC. Requested by Tamer ("check www.munaxa.com and tell me what we can enhance").
Scope: **read-only review. Nothing on the website, Cloudflare or GitHub code was changed.**
Source read: `munaxa/munaxa` main `6c94dc4` (`apps/web`), `munaxa/munaxa-work` main (for what Work really does).

Labels: **[V]** verified, **[E]** estimated, **[O]** owner decision.

This review does not repeat today's three earlier reviews; it adds what they did not cover:

- [2026-12-21-website-ai-search-audit](../2026-12-21-website-ai-search-audit/) (Arabic pages, FAQ says only School is Arabic, "tamper-proof", mock-up names read as facts, /security page, legal name, pricing answer, alt text, favicon)
- [2026-12-21-website-crawl-index-audit](../2026-12-21-website-crawl-index-audit/) (http:// not redirected, HSTS preload list, sitemap)
- [2026-12-21-website-offer-copy-review](../2026-12-21-website-offer-copy-review/) (Work page Bet A, now live)

## 1. How it was checked

- Lighthouse 12 (mobile = simulated slow 4G phone, and desktop) on `/`, `/work`, `/school`, `/docs`. [V]
- Full-page screenshots at 1366 px desktop and iPhone 13 for `/`, `/work`, `/school`, `/docs`, `/about`, `/contact`. [V]
- Response headers, `/api/demo` route code, fonts and image settings in the repo. [V]
- Compared the Work page text with what Munaxa Work actually has on main today. [V]

## 2. Scores today [V]

| Page | Phone performance | Phone LCP | Desktop performance | Accessibility | Best practices | SEO |
| --- | --- | --- | --- | --- | --- | --- |
| `/` | 77 | 5.0 s | 93 | 96 | 100 | 92 |
| `/work` | 78 | 5.4 s | 95 | 95 | 100 | 92 |
| `/school` | 72 | 6.9 s | 96 | 96 | 100 | 92 |
| `/docs` | 78 | 5.5 s | 98 | 96 | 100 | 92 |

Good already: desktop is fast (LCP 1.2 to 1.8 s), no layout shift (CLS 0) anywhere, best practices 100, clean design, the new Work page is strong, demo form has a hidden anti-bot field, HSTS and basic security headers are set. Google's "good" line for LCP is 2.5 s, so phones are the weak spot.

## 3. Enhancements, ranked

| # | Priority | What we found | Why it matters | Proposed fix | Needs owner? |
| - | -------- | ------------- | -------------- | ------------ | ------------ |
| 1 | **High** | **The Work page sells Performance reviews and Training, which were taken out of the Work menu on 10 Dec** (work#150: "Growth (performance, career, learning) removed from the admin menu"). `/work` still shows "04 · Performance: Reviews built on a year of evidence", "4 connected modules: … and performance", "Training records", and the meta description says "…and performance". [V] | A customer who books a walk-through will ask to see it and it is not there. | Remove Performance and Training from `/work` (copy, stats, mock-up, meta, JSON-LD), replace with things Work really has (see #2). | No, copy fix (but owner may prefer to bring Growth back instead) |
| 2 | **High** | **The Work page never mentions the phone app or most of what was built in Dec.** Not on the page: Android and iPhone app (clock in/out only inside the work area, leave, claims, payslips, push notifications, fingerprint unlock, stays signed in), employee and manager web portals, fingerprint attendance devices (connector), overtime and claims, loans and advances, end-of-service, bank transfer list, 14+ Excel HR reports, announcements, letters. The Work brochure and user manual PDFs (EN + AR) exist but are not linked. [V] | These are the things a Jordan HR manager compares against ZenHR/Bayzat/Dawam. Today the page looks smaller than the product. | Add a "On every employee's phone" section with 2 to 3 real app screenshots, a short "Also included" refresh, and a "Download the brochure (PDF)" link. | **Yes [O]**: new page content and which screens to show |
| 3 | **High** | **The contact form can be used to send Munaxa emails to anyone.** `/api/demo` sends a welcome email to whatever address is typed. The only guard is a hidden field; there is no rate limit and no CAPTCHA. [V] | A script can send thousands of Munaxa-branded emails to strangers. Resend may suspend the account and `mail.munaxa.com` loses its sender reputation, so real leads stop arriving. | Cloudflare Turnstile (free, no puzzles for real people) on the form + a Cloudflare rate-limiting rule on `/api/demo` (for example 5 requests per 10 minutes per IP). | No for code; Turnstile site key is made in the Cloudflare dashboard [O, 2 minutes] |
| 4 | **High** | **Still open from this morning:** `http://www.munaxa.com` answers 200 over plain HTTP (re-checked 06:21 UTC). [V] | Visitors and forms can be read or changed on public Wi-Fi. | Cloudflare > munaxa.com > SSL/TLS > Edge Certificates > **Always Use HTTPS: On**. | **Yes [O]**: one switch in Cloudflare |
| 5 | **High** | **Slow on phones: LCP 5.0 to 6.9 s.** Two causes: (a) images are not optimised: `/_next/image` returns the original PNG (about 300 KB each, `content-type: image/png`) at every size because the Cloudflare Worker has no image binding, so phones download about 1 MB too much on `/`; (b) 7 web fonts (about 260 KB) are preloaded on every page, including 4 Arabic weights and a code font on English pages. [V] | Slow first screen on mobile data loses visitors and is a Google ranking signal. | Pre-convert the 3 dashboard shots and the School logo to WebP/AVIF in phone and desktop sizes (or turn on Cloudflare Images for OpenNext); `preload: false` for the Arabic and mono fonts; give static images a browser cache (`max-age`, today only `s-maxage`). [E] phone LCP about 2.5 to 3 s. | No |
| 6 | Medium | **No "Sign in" link for existing customers** anywhere in the header or footer. [V] | Customers and employees who type munaxa.com cannot find their way into Work, School or Docs. | Add "Sign in" to the header (and footer) with a small menu: Work, School, Docs. | **Yes [O]**: which addresses to link |
| 7 | Medium | **No WhatsApp, phone, email or address** on the site; the only way in is the form. [V] | In Jordan most first contact is WhatsApp; a buyer who wants a quick question answered leaves. | WhatsApp Business button on product pages + email and city in the footer. | **Yes [O]**: number, and whether to show it |
| 8 | Medium | **Homepage leads with School** ("Run the school" first, School tab first, School section first), while the sales focus is Work in Jordan (today's Bet A). [V] | Most homepage visitors see the product we are not pushing first. | Put Work first in the hero line, the product tabs and the sections. | **Yes [O]** |
| 9 | Medium | **No proof or price signal:** no customer names, quotes, case study, or "how buying works". [V] | Buyers trust a new company less without one. | When ready: a founding-customer line (the 20 Dec pricing plan suggests 40% off year 1 for the first 10 per app), and one real quote once a customer agrees. | **Yes [O]**: after prices are picked |
| 10 | Medium | **Phone layout:** the menu wraps onto two lines with no compact menu; the dashboard screenshots are unreadable at phone width; pages are very long on iPhone (about 11,900 px, 14 screens, for `/`, `/work`, `/school`). [V] | Long scrolling and tiny pictures on the device most visitors use. | A compact menu button on phones; show a phone-sized screen (the real Work app) instead of the full desktop dashboard on small screens; tighter number blocks. | No (design polish), owner sees mockups first |
| 11 | Medium | **Text contrast fails accessibility rules** (WCAG AA 4.5:1): teal `#00998e` on white is 3.5:1 (product labels and "Explore" links), grey `#667085` on dark `#101828` is 3.6:1 (security audit-log panel); `/work` jumps heading levels. [V] | Hard to read for people with weaker sight and in sunlight; lowers accessibility score. | Use a darker teal for small text (about 4.5:1 or more on white), lighter grey on dark panels, fix the heading level. | No |
| 12 | Low | No **Content-Security-Policy** header. [V] | Extra protection if a script ever gets injected. | Add a CSP in report-only mode first, then enforce. | No |
| 13 | Low | Lighthouse SEO is 92 only because it reads Cloudflare's `Content-Signal:` robots line as unknown. [V] | Google ignores unknown lines; no real effect. | Nothing to do; noted so nobody chases it. | No |

## 4. Suggested order

1. **Owner, 2 minutes in Cloudflare:** Always Use HTTPS on (#4), and make a Turnstile widget for www.munaxa.com (#3).
2. **Safe fixes that add no feature** (one PR in `munaxa/munaxa`, can be built on "go"): #1, #3 code, #5, #11, #12, plus the copy fixes from the AI-search audit (Arabic FAQ answer, "tamper-evident", "Example" labels, alt text, favicon).
3. **Owner picks**, then build: #2 (phone app section + brochure link), #6 Sign in, #7 WhatsApp/contact, #8 Work first, #10 phone layout, #9 after prices.

Arabic pages (AI-search audit #1) remain the biggest content gap and are the natural next step after these.

## 5. Not done

- No Lovable app was built: the site already lives in `munaxa/munaxa` and deploys on push to main, so a separate Lovable site would be a second copy to keep in step.
- Lighthouse numbers are lab tests from a cloud machine, not real visitors; Cloudflare Web Analytics (already on the site) shows real-visitor speed.
