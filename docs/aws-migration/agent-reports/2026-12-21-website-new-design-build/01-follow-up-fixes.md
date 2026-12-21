# Follow-up fixes after the owner checked the live site (21 Dec 2026)

All asked by the owner in the thread after the new design went live. [V] = verified.

| Owner said | Fix | Status |
| --- | --- | --- |
| "Fix it" (School admin "vs yesterday" showed e.g. 0.40000000000000057%) | munaxa/munaxa-school#69: attendance change rounded to one decimal (`apps/admin/src/app/(app)/page.tsx`). The API already rounds each daily rate to a whole number, so live data showed whole numbers; this keeps the card right if rates carry decimals. | MERGED 1f48a64, CI green. Not deployed (Testing off). [V] |
| "In docs section the audit log show uid not text" | munaxa/munaxa#282: /docs audit log example now shows who and when ("Dana Haddad · 09:42") instead of hash codes. Made-up names. | MERGED 5d6165c, LIVE. [V] |
| "legal, terms, delete your account should use munaxa corporate colors not work" | munaxa/munaxa#282: About, Contact, Privacy, Terms, Delete account and Work app privacy use the group navy (#2B3A67, platform `group` palette) and a navy hero picture (`public/art/corporate.webp`). Home page unchanged. | MERGED 5d6165c, LIVE: pages 200, `p-corp` served. [V] |
