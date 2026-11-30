# Munaxa Work redesign: approved look and rollout plan (30 Nov 2026)

## Decision

On 30 Nov 2026 at 20:30 UTC the owner approved the new look for all of Munaxa Work ("Approve, build it").

- Approved design: Claude Design canvas https://claude.ai/artifact/XmEDgEoNczJLC4GBxSQ9rK (private to the owner).
- Screens in it: admin home, attendance, employee profile, employee phone app.
- Screenshots are in the project files under `designs/2026-11-30-work-redesign/`.
- This replaces the narrower Attendance-only plan in `2026-11-30-work-attendance-design-review/`.

## The look

- A deep burgundy side menu (`#3b0d22`) with the white Work mark. The main area is soft grey (`#f6f4f5`), with white cards at a 16 px radius.
- The brand colour stays `#6E1E43` from `themes/work/palette.css`. Fonts stay Sora for headings and Inter for text.
- The menu groups are now:
  - **People:** Employees, Organisation, Hiring and onboarding.
  - **Time and pay:** Attendance, Leave, Payroll, Compensation.
  - **Growth:** Performance, Learning and careers.
  - **Company:** Documents and letters, Assets, Settings and access.
  - **Home** and **Approvals** sit at the top.
- The company switcher sits at the top of the menu, using Identity's organisation switcher. The top bar holds the language switch (English / عربي) and the person signed in.
- Each person is shown by name, not by employment ID, wherever the reader may read People.

## Rollout, one PR per step (munaxa-work)

| PR | Scope | Backend needed | Notes |
|----|-------|----------------|-------|
| 1 | **Shell:** new side menu, new groups, company switcher card, top bar. Admin first, then the manager portal. | None. `Sidebar` from `@munaxa/platform` takes a `className`, so this is a Work-only change and Docs, School and Control are untouched. | Permission filtering, Arabic/RTL and the access states are kept. |
| 2 | **Admin home:** greeting, quick actions shown by permission, 4 figures, approvals with Approve/Decline, attendance today, what's coming up. | The approvals queue only carries an opaque subject. Showing "Rania Saleh · Annual leave" needs a read that gives a name and summary for a leave, attendance or compensation subject. Small API work. | Approve/Decline use the existing approvals server actions. |
| 3 | **Attendance:** tabs, "Fix these" list, recalculation banner, Export and Recalculate buttons, names. | Recalculation, export and exception resolution endpoints exist. The weekly chart needs a new read (or is left out). | Security review for the new buttons. |
| 4 | **Employee profile:** one page per person with Overview, Job and contract, Pay, Leave, Attendance, Documents and History tabs. | Mostly existing reads (employment snapshot, leave balances, payslips, audit). | Replaces today's separate employment record pages. |
| 5 | **Every other list and form** restyled to the same cards, tables and badges (People, Leave, Payroll, Compensation, Performance, Learning, Documents, Letters, Assets, Workflow, Audit, Access). | None. | Mechanical, split into two or three PRs. |
| 6 | **Employee app (/me) and manager app (/team):** mobile-first home with shift card, Request leave, Payslips, Attendance, Letters and My requests. | **Clock in/out from the employee's own session** needs a "record own attendance" permission and route. New API work, with a security review. | The native phone app needs an Identity PKCE client first (open since 29 Nov). |
| Later | Search box and notifications bell. | New search and notification endpoints. | Left out of the UI until the endpoints exist, so no control does nothing. |

Each PR keeps the existing tests green, adds tests for the new pieces and ships nothing to Testing by itself. Testing gets the new images through the usual publish and pin steps.
