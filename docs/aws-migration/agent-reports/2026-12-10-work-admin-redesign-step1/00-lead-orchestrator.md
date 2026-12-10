# Work admin website redesign, step 1: Home, Approvals, All employees (10 Dec 2026)

**Result [V]:** the three admin screens in the owner's mockups were redesigned in the same look as the
employee website (munaxa-work#146): munaxa-work#148, branch `claude/project-thread-xgwoud`. Not
deployed (Testing is stopped).

## Scope and owner decisions
- Owner (09:29 UTC): "redesign the admin website in steps, only the attached" (3 mockups: Admin Home,
  Approvals, People > All employees).
- Checked against work main `80c5bca` before building. Already in Work: every Home figure, the
  decision list, payroll card, get started, the three Approvals figures, the employee list with
  search, Total, Add a person, New employee, Activate, Possible duplicates and the person-records
  notes.
- Not in Work, asked first (rule: no new feature without asking). **Owner picked "Build all three"
  (09:35 UTC):** admin alerts bell, Department filter, Status filter.

## What was built [V]
- **Frame (every admin page):** menu groups open like folders with their screens listed under them
  (Employees opens flat, as in the mockup), full-height rail, Admin badge, Switch organisation at
  the foot; top bar = search (Ctrl K), language with globe, bell, initials menu; breadcrumb at the
  top of the page. Clock removed (Home shows the date). The "+ New" menu was kept (not in the
  mockups, but it is the owner-approved 6 Dec quick way to add things).
- **Bell:** approvals waiting, attendance to fix, leave waiting. Uses the counts the menu already
  reads, so there is no new request and nothing the reader cannot already open.
- **Home:** Petra banner (owner's own picture, as in #146), company card, today at work (ring, bar,
  four tinted tiles), needs your decision, payroll, get started, quick access by menu group.
- **Approvals:** banner, Waiting / Overdue / Decided by you tiles, empty state, panels.
- **All employees:** heading with Total, Add a person, New employee; search + Department + Status
  filters (choices are the departments and statuses in the list); Job column; status pills (Active,
  Draft, Left); Activate and a row menu (open profile, open job or give a job); duplicates and
  about-records panels side by side.

## Mockup data errors fixed, not copied
- Home said "Munaxa Work" / "Munaxa Demo Company LLC" and "Tue, 10 Dec": now the signed-in company,
  a greeting by name, and today's real date (10 Dec 2026 is a Thursday).
- The list showed a position ("Accountant") under a "Department" heading and a company name as the
  department: the column is now **Job** (position, with its department under it).
- "Munaxa" is never translated (Arabic screens keep it in Latin letters).

## Checks [V]
`tsc`, `eslint`, admin vitest 109 files all pass (new tests: bell, filters, Left status),
`check-standards`, `check-localization`, `check-architecture`, Prettier 3.9.6. Local preview on
platform 1.6.1 (the version Work pins) with a mock API in English, Arabic (RTL) and dark mode.

## Screenshots (mock data)
01 Home EN, 02 Home AR, 03 Home dark, 04 Approvals with requests, 05 Approvals empty (as the mockup),
06 Approvals AR, 07 Approvals dark, 08 Employees EN, 09 Employees AR, 10 Employees dark,
11 filtered (Finance + Active), 12 bell and row menu open.

## Next [O]
- Owner: merge card for work#148 and this report. Deploy = admin image only, next time Testing runs.
- Next steps of the admin redesign: the owner sends the next screens.
