# Docs redesign built: Reading desk + revision line (22 Dec 2026)

Owner ask (Tamer, 22 Dec): redesign the Docs app "out of the box". Proposal: [2026-12-22-docs-redesign-proposal](../2026-12-22-docs-redesign-proposal/). Owner picked **Reading desk + revision line** (08:40 UTC), then asked for every other screen too ("Do the other docs screen also", "Finish all"). Owner approved the screens shown ("All are good and approve", 09:28 UTC).

Code: **munaxa-docs#214, MERGED 166c468** (22 Dec, CI green). No server, database or permission change. Not deployed.

## What changed

- **Shell:** dark green side menu (Docs colours from munaxa-platform), the approvals count as a solid badge.
- **Home:** one big dark card for what waits on you, with a white button; light tinted shadowed cards with a thin bar; "On your desk" document sheets.
- **Document page:** the document beside *Your decision*, *Where it is* and *About*; the revision line; folder tabs.
- **Every list:** one table look (dark green header band, calm labels, rounded shadowed panel), "Showing x of y", dates like "1 Sep 2025" (`lib/dates.ts`), filters named ("Status: any"), Add kept on the first row.
- **Approvals:** big card "waiting for you" + overdue / due in 7 days / covering cards; Inbox/Decided as folder tabs. Notifications, Delegations, Recycle bin: folder tabs instead of dropdowns or pill switches.
- **Reports:** report picker as cards. **Audit:** proper page frame. **Admin overview:** light cards.
- **Settings:** each setting has a plain name and hint in English and Arabic. Owner asked (09:54 UTC) to redesign the cards: one light shadowed card per setting with a thin bar, two a row; name and status word on top, value with Save beside it, default and technical key at the foot, "Use the default" link when changed.
- **Permissions:** first chain step reads "The whole organisation" instead of TENANT.
- Labels everywhere are calm, not CAPS. Arabic (right to left) and dark mode checked on real screenshots.

## Last fixes before merge

- Owner (10:23 UTC): Status column cut in the document list. The list now keeps 900px before the details panel sits beside it; on a laptop screen the panel moves under the list (shots all-screens/43-45). Owner OK.
- Picture tests flipped between CI runs. Cause: the CSS minifier rewrites `color-mix()` borders into a solid primary-500 fallback plus an `@supports` block, and builds replayed from the Turborepo cache let the fallback win (hard green edge). Fix: one plain token `--docs-edge` (primary-100, primary-900 in dark) for card and panel edges.

## Checks

- Local real stack (Postgres 16, Redis, API, web, demo seed): typecheck, lint, 552 logic/accessibility tests and 80 i18n tests pass.
- CI: picture baselines refreshed from CI's own renders (temporary CI step, removed before merge). E2E spec updated for the new Home heading. parse5 raised to 8.1.1 (audit GHSA-wp8c-jm64-5g84).
- Real screenshots: project files `designs/2026-12-22-docs-reading-desk/built/` (01-06 Home and document page; all-screens/11-42 every other screen, Arabic, dark, sign-in).

## Open points (not built, owner to decide)

- The permission picker still lists technical keys such as `document:view`; plain names would need a name per permission.
- Notification texts from the server write deadlines as ISO dates (server-side fix offered).
