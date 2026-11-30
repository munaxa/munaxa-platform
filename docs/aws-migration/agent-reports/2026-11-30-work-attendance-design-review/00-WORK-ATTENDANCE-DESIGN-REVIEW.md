# Work Attendance design review (30 Nov 2026)

Read-only review. Nothing in munaxa-work, AWS or Testing was changed.

- Design reviewed: Claude Design project "Munaxa Attendance Admin UI", one page `Work Admin - Attendance` (owner's artifact, migrated 30 Nov 2026 18:52 UTC). Its own notes say it was last synced with the repos on **23 Aug 2026** and built from `apps/admin/src/attendance/sections.tsx`.
- Compared with: munaxa-work `main` at `346ca8b` (admin `apps/admin/src/app/attendance/page.tsx`, `apps/admin/src/attendance/*`, `apps/admin/src/shell/navigation.ts`, `workspace-shell.tsx`; API `packages/modules/attendance/src/api/*`) and munaxa-platform `main` (Work theme `#6E1E43`, shell components).

## 1. What the design is

One admin screen, Attendance, on the Work theme: sidebar card, top bar with a search box, a header with "As of", **Export** and **Run recalculation** buttons, four stat cards with week-over-week deltas and a small bar, an amber "14 days await recalculation" banner, a tabbed table (**Days / Exceptions / Punches / Corrections**, with filter chips and Previous/Next), and a right column with **Needs a human** (exception queue by kind), **Leave state** (None / Approved / Unknown bars) and **Not shown here** (no names, no money, no coordinates).

It is not a redesign of all of Work. The other screens (People, Employment, Leave, Payroll, /me, /team and so on) are not in it.

## 2. What is good and worth taking

| # | Idea | Why it helps |
|---|------|--------------|
| G-1 | Tabs for Days / Exceptions / Punches / Corrections | Today's page stacks 8 sections (exceptions, days, awaiting recalculation, corrections, roster, shifts, schedules, imports) down one column. Tabs make it one screen of work. |
| G-2 | "Needs a human" queue in a right column | Puts the work beside the register instead of above it. |
| G-3 | Recalculation banner with a link | Today "awaiting recalculation" is a stat card plus a section far down the page; the banner makes the failure visible. |
| G-4 | Same tokens as the product | Colours, fonts, radius and components are the platform's own (`themes/work/palette.css`, Sora/Inter/JetBrains Mono, `StatCard`, `Tabs`, `Table`, `Badge`). Applying it is layout work, not a new design system. |
| G-5 | Honesty rules kept | Minutes not money, unknown leave shown as unknown, punches immutable. Same rules the current code follows. |

## 3. Gaps and problems

| # | Severity | Finding |
|---|----------|---------|
| P-1 | High | **Navigation is out of date.** The design has two groups, Operate and Configure, and puts Compensation, Performance, Learning, Career, Documents and Letters under "Configure". It is missing Approvals, Assets, Audit and Roles and access. The current menu has four groups (Workforce, Operations, Talent, Governance) and hides what the person has no permission for (`shell/navigation.ts`). Keep the current menu. |
| P-2 | High | **Controls with nothing behind them.** Search box (no search endpoint; the shell deliberately has none), theme toggle (◐) and ⌥ button, "Sandbox tenant" badge, filter chips, Previous/Next. Shipping these as-is would add buttons that do nothing. |
| P-3 | Medium | **Figures the API does not return.** `GET /attendance/dashboard` returns one day's counts only (`expected, present, late, absencePendingExplanation, openExceptions, awaitingRecalculation`). There is no "vs last week" delta, no exception count by kind or "oldest 3 days", and no leave-state breakdown. These need new API reads or must be dropped. |
| P-4 | Medium | **Things today's screen has that the design drops:** Arabic and right-to-left (`?lang=ar`), language switch, organisation switcher, sign-out, the "not permitted / not signed in / unavailable" states, the **Open** link from each row to the day detail page, and the Roster, Shifts, Schedules and Imports sections. |
| P-5 | Medium | **Actions exist in the API but are not in the admin yet.** `POST /attendance/recalculation`, `GET /attendance/export` (its own permission, `attendance.export`), `POST /attendance/exceptions/{id}/resolution`, day review/approval, correction decisions. The admin page still says "no controls because requests carry no principal", which is no longer true: Leave, Employment, Approvals, People and Organization already post through signed-in server actions. So Export and Run recalculation can be built, but they are real work, not styling. |
| P-6 | Low | **Punches tab.** The cross-employment event list (`GET /attendance/events`) is behind `attendance.event.read` (device ids, optional coordinates). The tab must show the "withheld" state for people without it, as the day page already does. |
| P-7 | Low | **Accessibility.** Fixed 1440 px width (no tablet/phone), icon-only buttons without labels, 4 stat cards where the real dashboard has 6 figures (Pending explanation and Awaiting recalculation would be lost or moved). |
| P-8 | Info | **Employment IDs, not names.** The design follows the module rule (names belong to People). Today's register shows the employment reference too. Unchanged by this design. |

## 4. Recommendation

Use the design for the **layout of the Attendance screen**, not for the shell or navigation. Keep the current menu, top bar, language switch and access states.

## 5. Plan to apply

| Step | What | API change | Size |
|------|------|-----------|------|
| 1 | Attendance layout: tabs (Exceptions, Days, Corrections, Awaiting recalculation, Setup = roster/shifts/schedules/imports), right column with the queue built from today's dashboard counts, recalculation banner, page links (`?page=`), mobile layout. Arabic kept. | None | Small PR in munaxa-work `apps/admin/src/attendance` + `app/attendance` |
| 2 | Actions: **Run recalculation**, **Export** (shown only with `attendance.export`), **Resolve** on an exception in the day page. Signed-in server actions like Leave. | None (endpoints exist) | Medium PR + security review |
| 3 | Punches tab (with withheld state) and filters (state, unit, date range) using the existing search reads. | None or small | Small PR |
| 4 | Week-over-week deltas, exception counts by kind with oldest age, leave-state breakdown. | New read model in the attendance module | Medium, only if wanted |

Not taken: search box, theme toggle, "Sandbox tenant" badge, the Operate/Configure menu.

Another thread is adding Work demo starter data in parallel; steps 1 to 3 touch only the attendance admin files, so they do not overlap.

## 6. Decision needed

Owner to choose: apply steps 1 to 3 (recommended), step 1 only, or hold.
