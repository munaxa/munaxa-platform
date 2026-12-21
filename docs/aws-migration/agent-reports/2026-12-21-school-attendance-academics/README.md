# School admin: Attendance and Academics redesigned like Work (21 Dec 2026)

Thread "Redesign School cards like Work". After the cards and tables, Tamer asked "What else need redesign?" and picked **Attendance and Academics**. He approved the mockups at 20:09 UTC, saying the big card on Grades and Behaviour should fit its text. At 20:10 he asked how a teacher edits or deletes homework added by mistake.

Code: [munaxa-school#71](https://github.com/munaxa/munaxa-school/pull/71). No server change and no new data. Not deployed.

## What changed
- **Attendance**:
  - A big card shows "Students marked x / y" with a "Mark all present" button.
  - Four status cards show Present, Late, Absent and Excused.
  - Class, date and period sit in one white bar.
  - Rows have word status buttons.
  - A floating bar shows "n not marked yet" and "Save attendance".
- **Academics** is now three tabs:
  - **Homework**:
    - The table shows a subject pill and a due badge.
    - Each row has a ••• menu with Change and Delete. Change loads the homework into the side form. Delete asks for confirmation.
    - The server already had PATCH/DELETE `/homework/:id`, but the screen never offered them. This answers Tamer's question.
  - **Grades**:
    - The "Overall average" big card fits its text.
    - A subject table shows bars.
    - CSV import sits behind an "Import grades" button.
  - **Behaviour**:
    - A points big card has Merits and Demerits stacked beside it at the same height.
    - The notes table has Delete. There is no edit endpoint for notes.
    - A side form adds a note.

## Checks
- tsc, eslint on the changed files and prettier 3.9.6 are clean.
- Checked in a local preview with a mock API, in English, Arabic and dark mode.

## Screenshots (real app, local preview)
1-attendance, 2-homework-change, 3-homework-menu, 4-grades, 5-behaviour, 6-attendance-arabic, 7-behaviour-dark (.jpg in this folder).

## Follow-up (20:32 UTC)
Tamer asked for the four Attendance cards to line up with the big card. The shared card board now stretches the small cards to the big card's height on every page that uses it. See 8-dashboard-aligned and 9-finance-aligned.

## Follow-up (20:35 UTC)
Tamer asked for the Homework, Grades and Behaviour buttons to act as real tabs, with the chosen tab joining its page, and for the tab text to scale with the tab. The tabs are now folder tabs: the picked tab and its page share one tinted panel. The tab text is 18px. See 10-13.
