# Work owner test fixes, 14 Dec 2026

Thread "Fix Work issues from today's test". Tamer tested Munaxa Work on Testing on 14 Dec 2026
(Testing up until 14:45 Amman) and sent fixes during the test. Everything below is merged to
munaxa-work `main`. **Nothing is deployed** to Testing by this thread.

## Pull requests

| PR | Merge commit | What |
| --- | --- | --- |
| munaxa-work#163 | `24446027` | Phone app: dropdowns, missed-punch dates, Home clock |
| munaxa-work#165 | `467a3feb` | Admin website: the rest of the list below |

Security review of #165: [2026-12-14-work-website-fixes-security-review](../2026-12-14-work-website-fixes-security-review/)
(0 C/H/M; 3 Lows found and fixed; re-reviews 01 and 02 show 0 open). **[V]**

## Phone app (work#163) [V]

1. Leave and hourly leave dropdowns (and every app dropdown) open as a proper list with a way back
   (`ListPickerField`). Mockup approved by owner first.
2. Missed punch: "Ask HR to fix" fills the missing day, not today; "Ask HR to add a punch" leaves the
   day for the employee to pick. Cause: the missed list showed 14 days but requests allow 7, so older
   days fell back to today; older days now say "speak to HR".
3. Home: the "In since" status pill under the map is gone and the clock is centred.

## Admin website (work#165) [V]

- Removed every "Not covered on this screen" / "What payroll does not do" boundaries note.
- Cards: one big maroon card plus white cards on Attendance (all sub-pages), Loans, Compensation,
  Recruitment and Onboarding. Tables: the rose-header, rounded "Balances" look everywhere.
- Excel-like drag column widths on every table (dragged column takes space from the columns after it;
  double-click resets).
- Breadcrumb steps are clickable links.
- Pay > Compensation redesigned as a hub of link cards like Payroll; Loans and advances redesigned.
- Settings > Pay (and the other settings menus): clearer left menu with separator lines.
- Leave types and claim types: Delete (retire, past requests keep the type) and the Workflow
  configuration row look (step chain). The Approval workflows page stays as it is.
- New companies get the usual leave and claim types (with manager then HR steps) automatically.
- Every Delete opens a confirmation pop-up (leave/claim types, work sites, public holidays,
  onboarding tasks, step time limit, payroll logo, structure items).
- Settings > Company structure: Delete for departments, positions, levels and legal entities
  (close/retire), offered only when nothing uses them; Clock-in areas moved here as "Work sites";
  Invitations removed from this menu (it lives in Users and roles).
- Cancel beside Save in folded Change forms (incl. Save approval steps).
- Home "Today at work": ring top left, four wide clickable cards.
- People > Hiring > Recruitment: tabs with counts (Open jobs, Pipeline, Candidates, Headcount
  requests) replace the "On this page" bar; open jobs as one table; pipeline as a board of stages.
- People > Hiring > Onboarding: tabs (Joiners, Not started yet, Overdue tasks, Checklists); joiners
  as one table. The mockup's "Progress" and "Next task" columns were left out: the joiners list has
  no task counts and adding them needs a new per-row read (owner told; add on request).

## Owner calls and notes

- **[O]** Review I-3: a deleted (retired) leave type's published rule stays, so accrual and the
  end-of-service payout still count its balance. Owner decides whether that is wanted.
- Checks run on each push: lint, typecheck, tests, build, standards, localization, dependencies,
  mobile, product isolation, all green on the merged head. The OpenAPI document was updated for the
  new leave type delete endpoint.
- **[O]** To see these on Testing: a new Testing deploy (Work images from `467a3feb`) and a new APK.
