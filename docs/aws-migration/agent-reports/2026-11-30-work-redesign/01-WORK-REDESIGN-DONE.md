# Work redesign: all six steps built

Date: 30 Nov 2026. Owner instruction, 21:37 UTC: "Do all without stop, then merge after finish."

Built in two munaxa-work pull requests:

| PR | Steps | State |
| --- | --- | --- |
| munaxa-work#81 | 1 shell (burgundy menu, new groups, company card with organisation switch), 2 admin home (today figures, decisions waiting, quick actions) | merged 5b97f56 |
| munaxa-work#82 | 3 Attendance, 4 employee profile, 5 every admin screen, 6 employee and team portals | merged be528e1 |

Nothing was deployed. Testing images publish on merge as usual (owner-approved 25 Nov); moving Testing to them needs the owner's yes.

## What changed

**Step 3, Attendance.** The eight sections stacked down one page are now four views behind tabs (exceptions, days, corrections, setup). The open exceptions stay in view beside whichever view is open, each linking to its day. Days awaiting recalculation show in a status banner with a "Recalculate" button. That button appears only for a role holding `attendance.recalculate`, and it calls the module's existing idempotent `POST /attendance/recalculation`; the server checks the permission again. A view is a link (`?view=`), so it works without a script and can be shared. The route's `loading.tsx` was removed because a loading boundary above a page with a form drops the action's redirect; a test pins that.

**Step 4, employee profile.** Eleven sections down one page are now seven tabs (overview, job, leave, attendance, documents, growth, company), under a header with the person's initials. A tab is a link (`?tab=`) that keeps the reader's `asOf`, so changing tab never changes the moment of the record being read. Actions that change the record stay on the overview tab.

**Step 5, every admin screen.** The quiet page colour, 16px card radius and soft card shadow are set through the theme's own variables in `apps/admin/src/app/globals.css`, so every design-system component follows without a fork of the platform.

**Step 6, employee (/me) and team (/team) portals.** The same tokens, a burgundy header band (the theme's dark variant, white text at 16.6:1), and on the employee home thumb-sized quick links: request leave, my requests, and for a line manager, my team.

## Left for later, on purpose

- **Clock in and out from the phone.** It needs a new self-service attendance permission and route, plus a security review (location, device, abuse), before it is built. It was not faked in the screen.
- **Names of approval subjects on the home screen.** The pending-approvals read gives the type, not the person or summary. Showing "Rania, 3 days annual leave" needs a read that names the subject.
- **Search and notifications.** No endpoints exist yet.
- **Weekly attendance chart.** Needs a weekly summary read.

## Checks

Each PR ran the repository's CI: standards, architecture, localization, lint, typecheck, tests, build, product isolation, images and mobile. Locally: check-localization, check-standards, check-architecture and Prettier 3.9.6 passed. A full local install is not possible here (private package registry), so lint, types and tests were proven in CI.
