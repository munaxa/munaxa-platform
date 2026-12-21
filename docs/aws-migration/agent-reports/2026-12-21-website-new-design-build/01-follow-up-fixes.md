# Follow-up fixes after the owner checked the live site (21 Dec 2026)

All asked by the owner in the thread after the new design went live. [V] = verified.

| Owner said | Fix | Status |
| --- | --- | --- |
| "Fix it" (School admin "vs yesterday" showed e.g. 0.40000000000000057%) | munaxa/munaxa-school#69: attendance change rounded to one decimal (`apps/admin/src/app/(app)/page.tsx`). The API already rounds each daily rate to a whole number, so live data showed whole numbers; this keeps the card right if rates carry decimals. | MERGED 1f48a64, CI green. Not deployed (Testing off). [V] |
| "In docs section the audit log show uid not text" | munaxa/munaxa#282: /docs audit log example now shows who and when ("Dana Haddad · 09:42") instead of hash codes. Made-up names. | MERGED 5d6165c, LIVE. [V] |
| "legal, terms, delete your account should use munaxa corporate colors not work" | munaxa/munaxa#282: About, Contact, Privacy, Terms, Delete account and Work app privacy use the group navy (#2B3A67, platform `group` palette) and a navy hero picture (`public/art/corporate.webp`). Home page unchanged. | MERGED 5d6165c, LIVE: pages 200, `p-corp` served. [V] |
| "Always use employee name sally" (coordinator noticed "Dana Haddad" on /docs) | munaxa/munaxa#283: audit log signer and form name placeholders (School, Docs, Contact) say "Sally Haj". | LIVE 19d8ba4. [V] |
| "What about the main banner in hero?" | munaxa/munaxa#283: home page hero also in corporate navy. | LIVE 19d8ba4. [V] |
| "How to back to munaxa.com main page when i am on work or docs?" | munaxa/munaxa#283: "Munaxa home" link in the Work, School and Docs top bars (phone menu already had it); footer "munaxa" links home. | LIVE 19d8ba4. [V] |
| "in docs the built for audit line is not readable its black" | Root cause: dark sections used class `dark`, which the platform theme also uses for dark mode, so its `--accent` (#1d2939) replaced the light accent. Renamed to `night` / `--hi` (munaxa/munaxa#283). | LIVE 19d8ba4: eyebrow now rgb(191,224,164). [V] |
| "Also make the upper bar locked" | munaxa/munaxa#283: top bar fixed while scrolling, dark and blurred; anchors land below it. | LIVE 19d8ba4: header `position: fixed`. [V] |
| "You should take it from platform, also the web site have different logo color" (School colour) | munaxa/munaxa#284: the site was on `@munaxa/platform` 1.3.0, from before School moved to abyssal teal (#063F47, chosen 1 Dec). Bumped to ^1.8.0 (+ root pnpm override so `@munaxa/theme` shares it; lockfile refreshed by a temporary workflow, then removed). Product colours in `bold.css` now copied from the platform palettes (brand/950/300/400/50); School art recoloured. | LIVE fde6f2e: School logo on dark is #669BA5 (checked pixel colour of the served lockup). [V] |
| "in work in apps section the android and iphone apps are ready" | munaxa/munaxa#284: "The Munaxa Work app for Android and iPhone" (no "coming soon"). | LIVE fde6f2e. [V] |
| "In main titles, dont use 2 colors in one sentence, use the product color" | munaxa/munaxa#285: every hero title is one colour, the product's platform shade (palette 300); corporate on Home/About/Contact/legal. | LIVE 92cb4b0. [V] |
| "make the product link in upper right bar more visible" | munaxa/munaxa#285: other products as white-outlined buttons with their colour dot. | LIVE 92cb4b0. [V] |
| "remove munaxa home link ... app name in a different place, show me" | munaxa/munaxa#286: top left of Work/School/Docs is the Munaxa logo (home link, as on Home); the app logo opens the banner above the title. Shown as pictures, owner said "Ok". | LIVE 7f06523. [V] |
