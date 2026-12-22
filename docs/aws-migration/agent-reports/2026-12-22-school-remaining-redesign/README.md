# School admin: remaining pages redesigned (22 Dec 2026)

**Repo:** munaxa-school, [PR #73](https://github.com/munaxa/munaxa-school/pull/73) (branch `claude/project-thread-dfkfz8`).
**Status:** owner approved the real screenshots on 22 Dec 2026 ("Yes", 10:15 Amman). Merged. **Not deployed.**
No server, database or API change. Front end (admin web) and i18n text only.

## What the owner asked

1. "Is there remaining thing to redesign?" then "Show me the redesign first, also fit to window" (full width, no max width).
2. "Make users and roles as munaxa work".
3. "Do that, and the other previous", then "Ok then show me" for the last ten pages that had only the global look.

## What changed [V]

- **Fit to window:** about 53 pages changed from a centred max width to full width.
- **Users and roles** (like Work): one page `/settings/users` with folder tabs *People with access* and *Roles*;
  a person page with role switches grouped by area (`lib/role-catalogue.ts`, fixed one-line role texts).
  `/settings/roles` redirects to the Roles tab.
- **School setup:** one page `/structure` with folder tabs Schools, Grades and classes, Rooms, Academic years,
  Subjects. Old routes `/structure/schools|academic|academic-year` redirect, so readiness links keep working.
  Academic year Delete now asks first.
- **HR:** Leave (big card "waiting for your answer" + tabs, leave types table + side form), Attendance settings
  (Save and Cancel), Training, Performance, Organisation, Assets, Recruitment (table + side form, shared
  `components/side-form.tsx`).
- **Last ten pages:** Subscription (big card days until renewal), Admissions reports (big card waiting for
  approval + folder tabs + filter bar), Attendance tools (big card corrections waiting + tabs), Fee list (side
  form, kinds as words), Payroll, Student ID check, Finance reports, Sign-in settings, Modules (panels, no CAPS).
  Lesson plans already matched.
- Dates show as "1 Sep 2025"; statuses as words, never CAPS.

## Checks [V]

- Type check and lint clean; Prettier clean; PR CI green before merge.
- Screenshots from the real admin app against a local mock API (mock data, real code): `screens/`
  (`a-*` first round, `b-*` last pages; Arabic and dark mode included).

## Open points

- [U] Admissions reports, Subscription and Fee list pages were written in English only before this change;
  they still show English text in Arabic mode (unchanged, translation not part of this ask).
- [O] Goes live with the next School deploy.
