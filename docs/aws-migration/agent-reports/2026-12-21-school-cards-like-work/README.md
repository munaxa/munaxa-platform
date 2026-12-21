# School number cards like Work (21 Dec 2026)

**Asked (Tamer, 21 Dec 2026 18:06 UTC):** "Can you redesign the school cards as we did in work? To not be as ai created, show me first."

## What was shown and picked
- Reference: Work's 13 Dec owner rule ("coloured cards are AI typical design, unify the colour, make one card big with the rest as rectangles"), `munaxa-work apps/admin/src/shell/stat-board.tsx`.
- First mockup: big teal card + white cards. Owner asked for other designs: four looks shown (`mockup-four-options.png`: A big card + white, B one white strip, C one teal band, D ring + list).
- Owner: "Show me big card and shadowed card not white" -> three shades (`mockup-shadowed-shades.png`). **Owner picked 1: very light teal** (card, 18:25 UTC).

## Built
PR [munaxa-school#70](https://github.com/munaxa/munaxa-school/pull/70), branch `claude/project-thread-dfkfz8`.
- `apps/admin/src/components/stat-board.tsx`: `StatLead` (big dark teal `primary-800` card, optional button), `StatCard` (very light teal card, soft shadow, `primary-400` bar), `StatBoard`.
- `SchoolStat` / `StatTile` now render `StatCard`; tinted tones (teal/sky/sand/rose) and tile icons removed. Colours come from the School palette tokens (munaxa-platform), none hand-picked.
- Big card per page: Dashboard attendance today (Open attendance), Finance overdue accounts (Collections), My classes + class page missing homework, HR dashboard pending approvals (Leave), Transport over capacity, Collections overdue 90+ days. Students, Employees and My HR: light cards only.
- No figure added or removed. Dashboard finance figures keep the privacy rules. 2 new i18n keys (en, ar).

## Owner follow-up (18:41 UTC)

Owner: the big card in Finance and HR was not tidy with the text. Fix shown (`7-finance-big-card-fix.png`, `8-hr-big-card-fix.png`), owner "Ok its better": the big card stays short with its text and button together, and pages with five or more cards put them three to a row on wide screens.

## Tables (owner 18:45-18:52 UTC)

Owner: "Show me the tables to check if it need redesign". Real screenshots of today's tables (`tables/0-tables-before.png`: different header styles, names and actions on each table, CAPS statuses, Parents squeezed) and a Work-style mockup (`tables/0-tables-mockup.png`) were shown. **Owner picked "Build it on all tables".** Built in the same PR #70:
- `globals.css`: every `Table` and `DataGrid` on School screens: white rounded panel with soft shadow, light teal header band with rounded ends, soft row lines; a table inside a card uses the card as its panel. Numbers no longer in a code font; status badges become soft pills.
- `components/table-parts.tsx` + `lib/table-format.ts`: initials + name + Arabic name, one "Open", a "..." row menu, statuses in words, dates as "1 Sep 2025".
- Students, HR & employees, Parents and Finance (largest accounts) laid out as the mockup. Students: Edit/Delete in the "..." menu. Parents: App access and Delete moved into the parent's window. Every Delete still asks first.
- CAPS status codes in words on the other tables (finance, cards, attendance, JoFotara, timetable, subscription, student tabs). New i18n keys `table.*`, `people.studentStatus.*` (en, ar).
- Real screenshots: `tables/1-` to `tables/8-` (English, Arabic, dark, row menu, parent window).

## Owner follow-ups on the tables (19:22-19:33 UTC)
- "Open" is a plain button (no arrow); the "..." is an icon button (`tables/9-`).
- "Copy the work's tables specs" + "page number inside the table" + "extend the title like work's table": `components/school-grid.tsx` (`SchoolGrid`) wraps the platform DataGrid on all 10 grid screens and draws Work's footer inside the table panel ("Showing 1-25 of 30" + numbered page buttons); `components/column-resize.tsx` (port of Work's) lets every column title be dragged wider, double click resets; the header stays in view while a long table scrolls (75% of the screen); Work's row and header spacing (`tables/10-` to `15-`, English, Arabic, dark).
- Delete a student: the profile already shows Delete only for a record with nothing recorded (server `deletability`; anything with history must be withdrawn). Owner: "delete inside the profile" -> removed from the table's menu, which keeps Edit.

## Checks
Admin `tsc` and `eslint` clean (2 older warnings in fleet/live-map), Prettier 3.9.6 clean. Pages viewed in a browser against a mock API in English, Arabic and dark mode: screenshots `1-` to `8-` here.

## Not done
Not deployed. It goes out with the next School image on Testing.
