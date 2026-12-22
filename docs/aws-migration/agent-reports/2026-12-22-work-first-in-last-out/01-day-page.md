# Addendum 01: attendance day page in the owner's pick (22 Dec 2026)

Owner picked "Tabs plus side panel" (18:52 UTC) and said the screenshots "look right" (21:00 UTC).
munaxa-work#198, admin only, no server, permission or route change.

- Cards: worked time (first to last punch, e.g. 08:04 to 16:42), came in, went home, extra time
  ("needs approval to pay": payroll pays overtime only from approved overtime requests), leave.
- Folder tabs (`?tab=`): Punches, Fixes, All figures, History. The old sections moved under Fixes,
  All figures and History; nothing was removed.
- Punches tab: each punch with how and where; "Away N min, no leave asked" on a clock out followed
  by a clock in.
- "+ Add a missing punch" and each punch's ••• menu (Change the time, Take it out) open the same HR
  direct correction (`attendance.correct.direct`) in a side panel with Save and Cancel. The old
  "Fix a punch" card is removed.
- No previous/next day buttons (not approved).
- Screenshots (sample punches 08:04, 12:30, 13:05, 16:42): project files
  `designs/2026-12-22-attendance-day-redesign/built/` (EN, AR, Change the time panel).
- Checks: admin tsc, eslint, prettier, standards and localization clean locally; CI on the PR.
- Not deployed. Testing is off.
