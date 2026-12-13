# Work: fixes from the owner's test on 13 Dec 2026 (27 items)

**Date:** 13 Dec 2026
**Owner ask:** Tamer tested Work in Testing on 13 Dec. He listed 27 fixes and approved a mockup for every redesign. At 11:50 UTC he said "Shutdown the test and start fix".
**Result:** every item is built except item 3, which was a question and was answered. Merged in munaxa-work #157, #158 and #159, and munaxa-identity #78. **Nothing is deployed.**

## Pull requests

| PR | What | Merge |
| --- | --- | --- |
| munaxa-work#157 | Parts 1-2: app fixes, leave counted in days, names instead of IDs, Leave, Payroll and Claims pages, Settings | `dbe1c7e` |
| munaxa-work#158 | Parts 3-4: report builder, 9 new reports, leave-type filter, Add a bonus | `3394f76` |
| munaxa-work#159 | Parts 5-8: Letters, Announcements, app items 25-27, Assets, Company structure, Approval workflows and stand-ins, Users and roles, Approvals, Home | `0823a08` |
| munaxa-identity#78 | Four add-on roles: "extra permissions" given beside a person's role | `e54e751` |

## The items

### Mobile app

| # | Item | What was done |
| --- | --- | --- |
| 1 | Phone status bar unreadable | Clock and icons are white in dark mode and black in light mode. Over the burgundy band they are always light. |
| 2 | Dark mode pop-ups need a darker backdrop | Sheets and dialogs get a darker barrier and an edge in dark mode. |
| 4 | Missed punch could be requested twice | After a request, the "Ask HR to fix a punch" button and the Home card turn into "Sent to HR". |
| 8 | "You missed a punch" too plain | It is now an amber alert at the top of Home with an "Ask HR to fix" button. Tapping it opens the same fix flow as before. |
| 25 | Request types grouped | One "New request" button with four choices: Leave (day types and Work from home), Hourly leave (its own list), Overtime, Reimbursement. |
| 26 | One calendar style | Every date and time picker is one small pop-up with a full-width button at the bottom. A leave range shades the days between. |
| 27 | Remove "My pay" from Home | Removed. The Pay tab stays. |

### Leave, Attendance, Pay

| # | Item | What was done |
| --- | --- | --- |
| 3 | Can HR undo approved leave after it is taken? | **Answered, not built.** HR "Cancel" already works on approved leave, even after its dates. It writes a balance reversal and attendance is recalculated. The payroll effect of cancelling in a finalized month was not checked. |
| 5, 6, 22 | IDs shown instead of names | The Corrections table, the Balances "Requests" table and the Audit "By" column now show names, with readable reason labels. The same sweep fixed every other spot where the admin site fell back to an ID. |
| 7 | One day of sick leave showed as "7 hours 30 minutes" | Owner chose "Always 1 day": a full day is 1 day and a half day is 0.5, whatever the shift length. Only hourly types count in hours. Leave rows written before this were **not migrated**; they keep their 450-minute days. |
| 9, 10 | Leave page tabs and cards | Tabs are now Requests, Balances and Waiting list. Leave types, policies and setup moved to Settings > Leave, with a shortcut on the page. One big card plus plain rectangles. |
| 11 | Payroll page | Tabs are now Overview, Pay runs and Pay periods. Loans keeps its own menu item. Pay setup moved to Settings > Pay. The Reports button was removed, because reports already live in Company > Reports. New cards. |
| 12 | Expense claims page | One big "Waiting for HR" card plus 4 rectangles. Claim types moved to Settings > Claim types. |
| all cards | Clearer card text | Shared card component: darker, bigger, semibold labels and bigger numbers. |
| 15 | Pay setup | Rebuilt as Settings > Pay, with a grouped menu and one card per setting. |

### Company and reports

| # | Item | What was done |
| --- | --- | --- |
| 13 | One report builder | A list of reports on the left and the chosen report's options on the right: dates, department, employee, leave type, file language and a column preview. 9 new reports, each behind its module's export permission; the money reports also need the salary viewer role. |
| 14 | Bonus | "Add a bonus": a fixed amount or a multiple of salary (basic or full fixed pay, chosen each time), for one person, a department or everyone. A second person approves, and the bonus gets its own payslip line. |
| 16 | Letters | Requests and Issued letters tabs. Letter types moved to Settings. Issued letters open and print, and the employee profile links to them. |
| 17 | Announcements | Sent, Planned and Drafts tabs. A 3-step writer with English and Arabic side by side, and a preview of the real app screen. |
| 18 | Assets | All, With employees and In store tabs. Asset kinds moved to Settings. Custody shows on the employee profile. A kind can have a mobile number (SIM cards; migration `20261213120000_assets_mobile_number`). New read `GET /assets/custody/open`. |

### Settings, Approvals, Home

| # | Item | What was done |
| --- | --- | --- |
| 19 | Company structure | New page with its own menu: org chart boxes with a side panel, plus Departments, Positions, Levels, Legal entities and calendar pages. |
| 20 | Approval workflows (owner: "it have 14 links") | 5 tabs: Workflows, Approval groups, Running now, History, Stand-ins. One row per approval, showing its step chain. Leave and claim steps can be edited. Pay change and payroll run steps are read-only. |
| 20b | Stand-ins on profiles | The admin profile shows "Away: X approves for them until ..." and "Standing in for Y until ...". |
| 21 | Users and roles | Two tabs: People with access (employees and outside users) and Roles (ready-made roles, who holds each, give or take). "Extra permissions" beside a role are 4 small add-on roles in Identity (identity#78): issue letters, assets, announcements, punch fixes. Identity still refuses giving a role to yourself, separation-of-duties breaks, and amounts without the salary viewer role. |
| 23 | Approvals | No banner and no developer note. Tabs: Waiting for me and Decided by me. One big card plus 4 figures, filter chips, and one list of everything waiting. |
| 24 | Home | No banner. A greeting with 3 buttons. A big "Waiting for your decision" card with In today, Late, Missed punches and On leave today. Today at work, Waiting for you and a payroll step bar. Away this week, Coming up (birthdays, work anniversaries, probation and contract ends, expiring papers, holidays) and People. Quick actions. Each panel shows only to someone with the permission behind it. |

## Security reviews

| Review | Covers | Result |
| --- | --- | --- |
| [2026-12-13-work-bonus-reports-security-review](../2026-12-13-work-bonus-reports-security-review/) | #158 | M-1, L-1 and L-2 fixed. 0 open Critical/High/Medium in the PR. |
| [2026-12-13-work-assets-custody-security-review](../2026-12-13-work-assets-custody-security-review/) | #159 Assets | L-1 and L-2 fixed. 0 open. |
| [2026-12-13-work-extra-permissions-security-review](../2026-12-13-work-extra-permissions-security-review/) | identity#78 and #159 Users and roles | L-1 and L-2 fixed (role reads have their own limit; members whose roles were not read show as "Not known"; Roles tab paging). 0 open. |
| [2026-12-13-work-home-approvals-security-review](../2026-12-13-work-home-approvals-security-review/) | #159 Approvals and Home | M-1 fixed: Home reads the workforce once, reads no files above 200 people, and reads at most 50 units. L-1 and L-2 fixed. 0 open. |

## Owner decisions still open

- **Pre-existing H-1, from the #158 review.** Pending and rejected recurring salary changes still reach payroll. This needs its own PR.
- **L-3.** An approver with a password but no two-step sign-in can approve punch fixes, which affect pay.
- **L-4.** An announcer with a password but no two-step sign-in can send company-wide push announcements.

## Not built (needs a new server read, or was left out)

- App: the stand-in's Home note "You are approving for Y", and "X (standing in for Y)" on employees' request steps. Both need a new self-service API.
- Approval workflows: editing step time limits.
- Home People panel: "Without a login" and "Without payroll profile". Each needs a per-employee read or a new server count.
- Home payroll panel: the "Pay date" and "Pay changes this month" lines.
- Assets: the kind "Code" column and an app "My assets" screen, as agreed with the owner.

## Next Testing start needs

1. The Work images from main (`0823a08`) and Identity from main (`e54e751`).
2. The new APK and iPhone build, both made from main.
3. One new Work migration: `20261213120000_assets_mobile_number`.
4. A Work roles reseed (the 4 new `work-extra-*` roles), then an Identity restart.
