# Work admin: a menu grouped by task (6 Dec 2026)

**Owner ask (Tamer, 6 Dec 2026 11:09 UTC):** "some links is inside tabs and some data difficult to
reach". He agreed to a review and a proposal first (11:10 UTC: "Yes make it fabulous").
**Owner decision (11:41 UTC, decision card):** "Full redesign (all 6 boards)".

**Result:** munaxa-work#122 MERGED `710e33e` (squash) [V]. CI green on the merged head: lint,
typecheck, test, build, images, mobile, product isolation, standards and localization [V].
979/979 admin tests [V]. Not deployed: Testing stays off until the owner says start.

## What the review found (main `5776467`) [V]

- 9 screens reachable only through a button inside another page: clock-in areas, leave setup,
  claims and overtime, new leave request, company structure, hire, new person, new job,
  payroll profile.
- Attendance hid 8 sections behind 4 `?view=` tabs.
- Long pages stacked many sections with no way to jump: career 16, learning 16, workflow 14,
  performance 11, compensation 10.

## What was built

| Part | What it does |
|---|---|
| Grouped side menu | People, Time and attendance, Pay, Growth, Company, and Settings at the bottom. Kept in the dark maroon Work look. |
| Sub-items | Attendance: Exceptions, Days, Corrections, Shifts and rota, Clock-in areas. Leave: Requests, Balances, Claims and overtime, Leave types. Payroll: Pay runs, Pay periods, Pay setup. Setup screens carry a gear icon. Folders open and close; the open state is remembered. |
| Settings | Company structure, Workflow configuration, Access, Audit. |
| Role-aware | Each item shows only if the person holds its permission; a folder opens at its first allowed child. |
| Counts | Approvals waiting, open attendance exceptions and leave waiting, read only when the person may see them. |
| Ctrl K search | Finds every screen and sub-screen in English and Arabic, with synonyms, plus a "Start something" group. |
| + New menu | Hire, New job, Request leave, Run payroll, Clock-in area, Leave type, by permission. |
| On this page | A sticky bar on pages with 5 or more sections, highlighting the section in view. |
| Collapsed menu | Icons only, with a pop-out list of sub-items on hover or focus. |
| Arabic | Full right-to-left labels; "Munaxa" untranslated. |

Main files: `apps/admin/src/shell/navigation.ts`, `work-nav.tsx`, `workspace-shell.tsx`,
`top-bar.tsx`, `new-menu.tsx`, `quick-actions.ts`, `rail-counts.ts`, `on-this-page.tsx`,
`app/payroll/page.tsx` (anchors), locales. No API, permission or database change.

Screenshots (built version): `/mnt/project-files/designs/2026-12-06-work-admin-navigation/built/`.

## Follow-ups

- Leave > Balances links to `/leave#leave-balances`; the anchor id ships in the attendance polish
  thread's next Work PR (after work#121) [V: agreed with that thread].
- "Approver stand-ins" goes under Settings in that same PR, gated on
  `identity.approval-cover.manage`, once its page exists [R].
- Deploy to Testing when the owner says start [O].
