# Owner test 20 Dec 2026: all 23 fixes

Thread: "Collect and fix issues from today's test". Tamer tested Testing on 20 Dec 2026 and listed 23 items. Each was confirmed or approved one by one. Mockups were shown first for 13 (Documents), 15 (Settings > Leave) and 21 (Claim types). At 09:26 UTC he wrote "Stop test and start fix", and all items were built together, as he had asked ("Work on all fix at onces").

## Pull requests

| Repo | PR | What |
|------|----|------|
| munaxa-work | [#188](https://github.com/munaxa/munaxa-work/pull/188) MERGED `b601396` | All 23 items in Work admin, /me and /team, plus server changes in attendance, organization and payroll |
| munaxa-docs | [#210](https://github.com/munaxa/munaxa-docs/pull/210) MERGED `fa6b0f0` | Item 9 (calendar) and item 22 (no reload) |
| munaxa-school | [#66](https://github.com/munaxa/munaxa-school/pull/66) MERGED `f7c2772` | Items 9 and 22; sign-in returns to the same page (item 1) |
| munaxa-control | [#33](https://github.com/munaxa/munaxa-control/pull/33) MERGED `808503b`, [#34](https://github.com/munaxa/munaxa-control/pull/34) MERGED `2f9003c` | Items 9 and 22 (#34 keeps the calendar file identical to the other websites) |

No database migration, no new permission or role, no infrastructure change. **Nothing is deployed** [V]. The next Testing start needs only new images.

## The 23 items [V]

| # | Owner's ask | What was built |
|---|-------------|----------------|
| 1 | Next day the site shows a blurred page with a "You're signed out" card | Work goes straight to sign-in and returns to the same page, with the loop guard kept. School now returns to the same page too. Docs and Control already did this. |
| 2 | Edit shifts; hide `night-ac5cb0` | **Change** side panel. The change applies from a chosen date (default today) by making a new version. Days before the date keep the old times, so attendance and payroll history do not move. The made-up code is no longer shown. |
| 3 | Edit rotas | Same Change from a date for rotas. People on the rota move to the new version from that date. |
| 4, 4b, 11 | "Waiting for HR" squeezed; tables narrow | Claims tables are full page width with no inner scroll. Approve / Reject opens a side panel with details and a comment box. All admin tables were swept. |
| 5, 5b, 5c | UUIDs and developer words on the attendance day page | Shows employee number and position. "How this figure was reached" is in plain lines. A punch now says "Replaces the 09:28 clock in". |
| 6 | Missing departure stays after HR fixes it; why under Exceptions | Exceptions became **To fix**: missing arrival or departure, employee fix requests and unmatched fingerprint punches, each fixed in a side panel. The row goes as soon as it is fixed. Late, left early and overtime are marks on Days. The HR-added clock-out now lands on the right day. |
| 7 | Overview does not show real info | It counts who the plan expects, including today's "not in yet". Housekeeping opens missed days from the last two weeks. The missed-punch card is labelled "last 14 days". |
| 8 | Fingerprint devices belong in Settings | Moved to Settings > Fingerprint devices. |
| 9 | One calendar like the app, in all websites | One pop-up calendar. For a period: tap the first day, then the last day, then OK; the days between are shaded and the list updates on OK, with no Enter needed. For a single date: one tap, then OK. In Work admin, /me, /team, Docs, School and Control. Pictures: [range, English](calendar-range-en.png), [one date, Arabic](calendar-day-ar.png). |
| 10, 10b | Salary from the person; salary history; never edited | "Set salary" on Employees without pay and on the profile. **Salary history** shows the start, then each raise or change with date, old and new amount, difference, reason, who entered it and who approved it. The only way to change pay is "Raise or change salary", which needs approval. |
| 12 | Shift/rota report | New **Shift roster** report: a month grid like Tamer's Excel (days 1-31 with shift names, plus totals). The rota import also reads the same grid. |
| 13 | Documents page redesign | Tabs All / Expiring soon / To check / History, figures, search and filters, one table, Upload side panel, and Document kinds moved to Settings. |
| 14 | Legal entity add fails | Only units that can carry a registration are offered. If there are none, it offers to allow it on the Company level in the same step. The level name now shows in the message. |
| 15 | Settings > Leave in one place | One page with one table of leave types. Change opens a side panel with name, days a year, rules and approvers in order. |
| 16 | Deduction kind typed by HR; apply to pay groups | Free-text kind (suggestions from the list) applies to one, several or all pay groups. Tax and SSC treatment stays "after tax and SSC" unless a listed kind is picked. |
| 17 | Add or edit a pay group | "+ Add a pay group" and Rename. New `PATCH /payroll/groups/:id/name`. |
| 18 | Salary structures empty | Grade forms: minimum to maximum salary, optional steps, and a warning when a salary is outside its grade. |
| 19 | Pay items: no Add | "+ Add a pay item" side panel. |
| 20 | Imports: no button, need template | "Download template" (Excel, EN/AR) and "Import salaries" with a preview. The server checks every row again before importing. |
| 21 | Claim types as cards with side panel | Full-width cards grouped Expenses / Overtime / Work from home. Each card opens a side panel. |
| 22 | Switching tabs reloads the whole page (all websites) | Tabs, chips and filter forms switch without reloading, in every website. The Users and roles chips filter at once. |
| 23 | Roles list too long for 200 people | Role panel shows a count, a search box, 10 per page and "See all in People with access". Several people can be given a role at once. The Employee role is summarised. |

## Checks [V]

- Work admin: tsc, eslint on every changed file, and 1,254 tests passed. Attendance module: 176 tests passed (database tests run in CI). Organization, payroll, leave and compensation modules lint clean. /me and /team: tsc, lint and tests passed.
- Calendar: checked in a real browser (Playwright). Picking a range sent `fromDate=2026-12-05&toDate=2026-12-12`.
- Docs, School and Control: their dependencies come from a private registry that this session cannot reach, so their type checks, lint, tests and image builds ran in CI only, and all passed before merge. Work CI also checks file size, circular imports and the API description; all passed.

## Security review

An independent review of work#188 (`53e59b6`) found 0 Critical, 0 High, 1 Medium, 3 Low and 7 Info: see `2026-12-20-work-owner-test-fixes-security-review/`. All four were fixed in `3cc48488`, and the reviewer's recheck found 0 open (one new Info: the `own:` pattern allows invisible direction marks, which Arabic needs; output is escaped):

- **M-1:** rota days are checked before anything is written. If a rota cannot follow a changed shift, the whole change rolls back. A test proves nothing is written.
- **L-1:** a document opens only from a click on this site.
- **L-2:** HR's own deduction kind is stored as `own:<words>`, so it can never equal a code the calculation acts on, and the server checks its pattern.
- **L-3:** the overview's planned counts run only for the days the overview shows, and are kept for one minute.

Info, not changed: actions that make several calls (give a role to several people, a deduction to several groups, the leave save) keep the writes made before a refusal. The plan reads at most 1,000 people.

## Notes

- **[O]** The calendar is two files copied into every website (no shared package release). A change to it must be made in all copies.
- No mockup was needed for items 2, 3, 6, 7, 9, 10, 12, 22 and 23: Tamer approved each plan in words.
