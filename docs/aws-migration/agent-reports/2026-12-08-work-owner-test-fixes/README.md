# Work: fixes from the owner's test of 8 December 2026

Thread "Fix Work issues from today's test". Tamer tested Munaxa Work in Testing on 8 Dec 2026, sent
the fixes in the project chat, then said "Start fix". All code is in **munaxa-work#135, merged as `41be977`**
(all 5 CI checks green). Not deployed: Testing is off until Tamer says start.

Labels: **[V]** verified, **[E]** estimated, **[U]** unverified, **[O]** owner action required.

## What was fixed

| # | Owner's ask | What was built |
|---|---|---|
| 1 | Approved leave, but the employee came to work: they cancel it, or HR does after checking attendance | Employee: "I came to work: cancel this leave" in the app and on /me, for approved leave **before it starts or on its first day** (days go back to the balance, reason `came-to-work`). Once a day of it has passed, only HR cancels (admin "Cancel", now also on leave already taken), after checking attendance. Security review M-1 narrowed the employee's part to this. [V] |
| 2 | Line manager and HR approver see the attachment on any leave, overtime or expense | They already could on the websites (team portal, admin); now every file is listed by name and opened one by one, on the websites **and in the app's approvals** ("Open the documents": photos full screen, PDFs in the phone's viewer). Employees open their own files too. Company-doctor rule unchanged. [V] |
| 3 | Many attachments, camera or device files | Up to **5 files** per leave request or claim, photos and files mixed (app: "Take another photo" / "Choose another file"; websites: several files in one picker). API takes `attachmentIds`, lists files at `.../documents`, and opens one with `?file=<id>`. [V] |
| 4 | Home cards aligned, equal sizes, each kind in its own section; show the design first | Design posted for approval (`/mnt/project-files/designs/2026-12-08-work-app-home-cards/proposed-home-cards.png`): "My pay", "My leave days" (2 equal columns), "Quick actions" (2 equal tiles). **Not built until Tamer approves.** [O] |
| 5 | Payslip "Taken off": one line each, e.g. "Social security deduction", "Income tax", as minus | App and /me payslip: no calculation text, one plain label per line, deductions shown with a minus. [V] |
| 6 | Sick leave must not carry from last year | At the year close, any sick leave type (code `sick`, `sick-…`, `…-sick`) never carries, whatever its rule says. Annual leave unchanged. [V] |
| 7 | App light / dark with Light, Dark, Follow system | Me > Settings > Appearance: Light, Dark, Follow system (default). A full dark palette checked for WCAG AA text contrast; the choice stays on the phone. [V] |
| 9 | /me Attendance: month and year pickers | Month and year lists with "Show" instead of Previous/Next (works without JavaScript). [V] |
| 10 | Push names "Overtime claim" or "Expense claim" | Every claim push now names its kind (English and Arabic), also "Work from home". [V] |
| 11 | Work from home is not a leave type | New request **Work from home** (beside Overtime and Reimbursement): one day, asked up to 3 months ahead, decided by the same steps (manager, then HR), **no leave balance used**, a working day. On an approved day the employee clocks in from home with no work site check and no location kept; the app says "Work from home today". "Work from home" was removed from the usual leave types. [V] |
| 12 | Clock in then out, nothing in "My attendance" | A punch now recalculates that day at once, and a day not yet calculated still shows its punch times. [V] |

Item 8 (payslip PDF) was already done in work#131.

## Owner actions after deploy [O]

- In the admin site, Claims > "Add the usual claim types" once more for Munaxa Group: it adds only the new "Work from home" type (existing types stay as they are).
- Delete the old "Work from home" **leave** type if the company added it earlier.
- Approve or change the home cards design (item 4).

## Annual showing 31 days [U]

Testing was off, so the live balance could not be read. Most likely 14 or 21 new days plus days
carried from last year (annual carries and is used first, owner rule 7 Dec), possibly with the
demo data's opening grants. To check on the next start: open the person's leave days in admin.

## Checks

- Unit/integration tests, typecheck, lint, build, migration safety, OpenAPI: all green on work#135 [V]. New
  tests: own cancellation, work from home (leave + attendance punch), several files, push kind
  names, sick leave not carried, attendance right after a punch, app appearance.
- Mobile: `flutter analyze` clean, 99 tests pass.
- Migration `20261208200000_leave_work_from_home` (adds `remote_work` to the two kind checks and a
  "no times, no money" check). Hand-written, additive.

## Independent security review

0 Critical, 0 High, 1 Medium, 3 Low. Fixed: **M-1** own cancellation gave back days already taken
(now only before the leave starts); **L-3** a refused request could lock uploads for a day (limit
now 10 waiting files); **L-4** the work-from-home check now asks for that exact day. Accepted
**L-2**: an approved work-from-home day accepts offline punches dated that day (same strength as the
existing offline and clock-skew checks). `?file=` cannot reach another request's file; list routes
use the same doors as downloads; tenant isolation holds.

## Next start of Testing

Deploy Work at `41be977` or later (one new migration, applied by CD), build a new APK (light/dark,
work from home, several files), then the owner actions above. No role or Identity change.
