# Munaxa School: walkthrough as a brand-new customer (29 Nov 2026)

Requested by Tamer (29 Nov 2026, 14:05 UTC): "test the school as a human client starting from
scratch and check what the application needs". Report only. No code was changed, nothing was
deployed, and AWS was not touched (Testing stays off, as Tamer asked).

Labels: **[V]** verified by doing it, **[C]** confirmed by reading the code, **[U]** not verified.

## In plain words

A school can be set up and run its first day in Munaxa School: the principal created the school,
campus, academic year, terms, grades, classes, subjects, fees, admitted two families, published a
timetable lesson, took attendance and sent an announcement. Many screens are solid.

But a real school would get stuck in three places before it could go live:

1. **Parents, students and teachers cannot see their own data in the apps.** Nothing in School
   connects a parent's login to their children, a student's login to their record, or a teacher's
   login to their teacher profile. A parent who signs in sees **no children**. [V]
2. **The school cannot let its own staff in.** Staff must use "Sign in with Munaxa", but only a
   Munaxa engineer can create a Munaxa account (a command-line script). The school's "New user"
   button creates a password the teacher is not allowed to use. [V]
3. **Bringing on a new school is an engineering job**, with about six manual operator steps,
   including configuration changes and restarts of two services for every new school. [V/C]

Fix those three first. After that, the biggest problems are the first sign-in of the principal
(stuck after turning on two-step verification), staff being forced to change a password they never
use, a broken Arabic layout, and a teacher app that only does attendance.

**Totals: 2 Critical, 7 High, 15 Medium, 10 Low.**

## How this was tested

- Ran from the repositories' `main` at the time: munaxa-school `c51dd62`, munaxa-identity `c75c3f3`,
  munaxa-platform `fbccf53` (shared packages built from source), munaxa-control `5c88e86` (read only),
  munaxa (website) `9a48a95` (read only).
- Local Postgres 16 and Redis. School API and School web portal (production build) on
  `localhost:3000/4000`; Munaxa Identity on `localhost:4100` as the sign-in provider.
- School configured the way production is meant to be: `IDENTITY_SIGN_IN=enabled`,
  `STAFF_PASSWORD_SIGN_IN=disabled` (staff use Munaxa only, parents/students keep School passwords).
- A headless browser (Playwright) acted as each person: principal, teacher, parent. Screenshots in
  [`screenshots/`](screenshots/).
- Licensing ran in local `DATABASE` mode (Control not running), so the Subscription page shows
  local data, not Control's.
- Not possible here: the Flutter mobile apps (no Flutter SDK in the session); they were reviewed in
  code only.

## The journey, step by step

| # | Step (as the customer) | What happened | Result |
|---|---|---|---|
| 1 | Find Munaxa School on munaxa.com | Product page with "Contact us" form only. No price, no trial, no demo account. A Munaxa person must reply. | Works, but sales-led only |
| 2 | Munaxa sets up the school | Operator ran `school:provision` (school + principal), created the principal's Munaxa account with a script, marked the email as checked with another command, added an Identity sign-in client for the school in configuration and restarted Identity and School. | Works, but 6 engineer steps (H-1) |
| 3 | Principal opens the School sign-in page | Enters school code, presses "Sign in with Munaxa", is sent to the Munaxa page (asks the organisation again), signs in. | Works |
| 4 | Principal lands back on School | "Your school role needs two-step verification. Turn it on in your Munaxa account" — no link where. | Blocked (H-2) |
| 5 | Principal turns on two-step verification | Found the setup page only by knowing its address. Typed a 32-character key (no QR code). Saved recovery codes. | Works, hard |
| 6 | Principal signs in again | **Still refused** with the same message. Only a fresh browser worked. | Blocked (H-2) |
| 7 | First dashboard | Shows the school's internal ID instead of its name, "SchoolAdmin / School plane" instead of the principal's name, ~40 menu items. "No active academic year · Finish setup". | Works, confusing |
| 8 | Press "Finish setup" | Opens Academic year, which needs a "school" and "campus" that do not exist yet; no hint where to create them. | Dead end (H-5) |
| 9 | Create school, campus, year, terms, grades, classes | Found under School structure / Academic structure / Academic year. Readiness checklist is excellent. Year activated. | Works |
| 10 | Add subjects, add a teacher in HR | Works. Teacher appears on Teachers list. | Works |
| 11 | Give the teacher a login | "Users & staff → New user" shows a temporary password. Teacher cannot use it (staff must use Munaxa); the school cannot create a Munaxa account. | Blocked (C-2) |
| 12 | Teacher signs in (after an engineer created her Munaxa account) | Forced to a "Set a new password" page that asks for the School temporary password. | Blocked (H-3) |
| 13 | Admit a family | Admission refused until fees exist ("Configure fees first"). After setting grade fees, two families admitted. | Works |
| 14 | Give the parent app access | Created a Parent user. Parent signs in, sees **zero children**. No screen links a parent login to the parent record. | Blocked (C-1) |
| 15 | Timetable | Created a plan, placed one lesson with the teacher, published. One slot at a time. | Works, slow |
| 16 | Teacher takes attendance (web) | Picked Grade 1 A, marked one absent, saved. | Works |
| 17 | Announcement to parents | Published; reached the 1 parent who has a login. | Works |
| 18 | Arabic | Switched language: layout wider than the screen, menu and sign-out button cut off. | Broken (H-4) |
| 19 | Teacher on a phone | Attendance page scrolls sideways. Teacher app (code): attendance, notifications, account only. | Gaps (H-6, M-12) |

## Findings, most important first

### Critical

**C-1. Parent, student and teacher logins are never connected to their records.** [V][C]
- Parent `omar.saleh@example.com` (Parent role, admitted family) signed in:
  `GET /api/v1/parent/children` returned `[]`.
- Teacher signed in with Munaxa: `GET /api/v1/schedule/teacher/current` returned 403
  "No teacher profile is linked to your account". Principal's "My HR" returned 403 "not linked to an
  employee record".
- Code: `Student.userId`, `Parent.userId`, `Teacher.userId` and `Employee.userId` exist in
  `prisma/schema.prisma`, the parent/student/teacher portals read them
  (`parent-scope.service.ts`, `student-scope.service.ts`, `scheduling.repository.ts`
  `teacherIdForUser`), but **no API, screen or script ever sets them** (searched the whole API).
  Database after the walkthrough: all four `userId` columns empty.
- Why it matters: the parent app, student app, teacher "my day", parent notifications (absence,
  fees), and staff self-service all depend on this. They cannot work for any real school.
- Suggested fix: admissions creates (or invites) the guardian's account and links it; a
  "Give app access" action on parent, student and employee profiles; HR "Teaching staff" creates and
  links the teacher profile and the login together.

**C-2. A school cannot give its staff a way to sign in.** [V][C]
- Production rule: staff sign in only with Munaxa (`STAFF_PASSWORD_SIGN_IN=disabled`).
  The teacher's School password was refused: `403 Staff sign in with Munaxa`.
- Munaxa Identity has **no screen or API to create accounts** (controllers: login, sessions, MFA,
  SSO, password reset only). Accounts are made by an operator script
  (`bootstrap-account.mjs`), and the email must be marked checked by another operator command
  (`account-email-verified`), otherwise School refuses the sign-in.
- School's "New user" still creates a School temporary password and shows it on screen
  ([screenshot 05](screenshots/05-new-staff-temporary-password.png)), which misleads the school.
- Why it matters: every new teacher, every replacement, every new school year needs a Munaxa
  engineer. A school with 80 staff cannot onboard itself.
- Suggested fix: when School creates a staff user, create (or invite) the matching Munaxa account
  in the school's organisation with a "set your password" email, already marked as checked; or let
  a school administrator manage their organisation's Munaxa accounts.

### High

**H-1. Onboarding a new school takes about six engineering steps and two service restarts.** [V][C]
Steps done here, in order: (1) `school:provision` one-off task with database access; (2) Identity
`bootstrap-account` script; (3) `account-email-verified` command; (4) add the school's client to
Identity configuration (`IDENTITY_OIDC_CLIENTS` + secret) and restart Identity; (5) add the same
client and secret to School configuration (`IDENTITY_SIGN_IN_CLIENTS`, `IDENTITY_SIGN_IN_CLIENT_SECRETS`)
and restart School; (6) in Control, create the customer, link the tenant and start a subscription.
On AWS, steps 4 and 5 are Terraform/secret changes plus redeploys. Suggested fix: per-school sign-in
clients stored as data (not configuration), and one "new school" action in Control that does the rest.

**H-2. The principal gets stuck after turning on two-step verification.** [V]
- First sign-in: "Your school role needs two-step verification. Turn it on in your Munaxa account,
  then sign in again." No link ([screenshot 02](screenshots/02-principal-two-step-required.png)).
- The setup page exists (`/api/auth/mfa/enroll` on Identity) but nothing points to it.
- After setting it up and signing in again, School **still** said two-step verification is
  required: the existing Munaxa session was reused without asking for the code. There is no sign-out
  link on either page. Only a fresh browser got through.
- Suggested fix: link straight to setup; after setup (or when School needs it) ask Identity for a
  fresh sign-in with the second step (`prompt=login` / `acr_values`), or end the old session.

**H-3. Staff who sign in with Munaxa are forced to change a School password.** [V]
The teacher, signed in with Munaxa, was sent to "Set a new password", which asks for the **current
School password** (the temporary one), and every page redirects there
([screenshot 06](screenshots/06-teacher-forced-password-change.png)). Staff do not have or use School
passwords. It only cleared after typing the temporary password the principal had seen on screen.
Suggested fix: skip the first-login password change for Munaxa sign-ins (and stop creating School
passwords for staff, see C-2).

**H-4. Arabic layout is broken.** [V]
In Arabic the page is wider than the window (1420 px content in a 1366 px window), the side menu
and its logo are cut off on the right, and the sign-out button is cut off on the left
([screenshot 07](screenshots/07-arabic-layout-clipped.png)). Role names, the activity feed and
"SchoolAdmin" stay in English. For a Jordan-first product this is the first thing a school will
notice.

**H-5. No guided first-time setup.** [V]
"Finish setup" leads to a page that cannot be used yet
([screenshot 04](screenshots/04-finish-setup-dead-end.png)). The correct order (School structure →
add a "school" inside your school → campus → Academic year → terms → Academic structure → grades →
classrooms → subjects → fees) had to be discovered by trial. "Add school" inside an already-created
school is confusing. Suggested fix: a setup checklist on the dashboard that walks through these in
order, with one school and campus created by default.

**H-6. The teacher app does only attendance.** [C]
Tabs: Class (attendance), Notifications, Account (`lib/features/teacher/teacher_shell.dart`). No
timetable, homework, grade entry or messages, and no "my classes" (teachers pick from every class).
The Flutter project has no `android/` or `ios/` folders, so there is no store build yet (the
School docs say App Links / universal links still need release configuration).

**H-7. Teachers see admin-only status and other people's activity.** [V]
Teacher dashboard: "No active academic year · Finish setup" even though the year is active
(`GET /academic-years/current` and `/feature-flags` return 403 for Teacher), with a link to admin
setup. The same dashboard lists school-wide audit activity, for example "User Create · Rana
Haddad" and other staff's sign-ins: a privacy issue.

### Medium

| ID | Finding | Evidence |
|---|---|---|
| M-1 | Every date field is US style `mm/dd/yyyy`, also in Arabic mode. Jordan uses `dd/mm/yyyy`; 03/08 will be entered wrongly. | [V] all date inputs |
| M-2 | Header and menu show the school's internal ID (`84260a11-…`) instead of the school name, and the role ("SchoolAdmin", "School plane") instead of the person's name. | [V] [screenshot 03](screenshots/03-principal-first-dashboard.png) |
| M-3 | Admission is impossible until fees are set (good message, but no way to admit without fees, e.g. moving existing students in mid-year). Admission form has no date of birth, gender or Arabic name; the guardian's Arabic name was silently filled with the English name (`nameAr: "Omar Saleh"`). | [V] |
| M-4 | Two separate places for fees: Finance → Fee configuration and Administration → Fee catalog. Unclear which one to use. | [V] |
| M-5 | Employee (HR) and login user are separate: ticking "Teaching staff" gives no access, and creating a user does not link to the employee. | [V] |
| M-6 | Every structure page asks to choose School and Campus again, even when only one of each exists. | [V] |
| M-7 | No bulk helpers: grades one by one (no KG to Grade 12 template), timetable one slot at a time (no bell times template, no auto-fill). A 20-class school needs hundreds of clicks. | [V] |
| M-8 | A teacher can take attendance for any class, not just the ones they teach, and sees Attendance settings, Student cards and Presence & gate in the menu. | [V] |
| M-9 | A staff member whose email is not marked checked gets "Munaxa sign-in did not complete. Please try again." Retrying never helps; it should say to contact the school administrator. | [V] |
| M-10 | The sign-in page shown to every customer claims "ISO 27001", "GDPR Ready", "JoFotara Connected" and shows invented live numbers (2,480 students, $48,200 outstanding, in dollars). Unverified compliance claims are a legal and trust risk. | [V] [screenshot 01](screenshots/01-school-sign-in-page.png) |
| M-11 | Teachers see the school-wide recent activity feed (see H-7); parents/students not checked. | [V] |
| M-12 | On a phone (390 px) the attendance page scrolls sideways (599 px wide). Teachers will mark attendance on phones. | [V] [screenshot 08](screenshots/08-phone-attendance.png) |
| M-13 | Administration → Integrations (JoFotara e-invoicing) is a blank page for the School Admin (403 on `/einvoicing/settings`). | [V] |
| M-14 | Website shows no price and no trial, while the in-app Subscription page lists Starter 49 JOD and Professional 149 JOD with raw feature keys ("ai assistant", "api", "automation"). Whether these plans match Control was not checked. | [V] [U] |
| M-15 | Two-step setup has no QR code: the principal must type a 32-character key into the authenticator app. | [V] |

### Low

| ID | Finding |
|---|---|
| L-1 | Raw system names shown to users: roles "BusSupervisor", "FinanceOfficer"; account holder types "SCHOLARSHIP ORG", "COURT ORDER"; activity "Auth Identity Mfa Required"; transport "ONE WAY". |
| L-2 | The year card says "Terms" while the readiness checklist says "Semesters". |
| L-3 | School code is asked on the School page, then "Organisation" again on the Munaxa page; the look changes from School teal to a plain navy page. |
| L-4 | Recovery codes have no copy, download or print button. |
| L-5 | Accessibility: subject colour buttons are read out as hex codes (`#2563eb`); School structure fields use placeholders instead of labels. |
| L-6 | Announcements: no attachments, cannot target one grade or class from the screen, reach only parents who have a login (1 of 2 here, see C-1). |
| L-7 | Grades can be deleted but not renamed. |
| L-8 | Academic year card shows "Classes 0" after four classrooms were added; Finance showed "Pending installments 2 / Active payment plans 0" after one pay-in-full admission. Looks inconsistent [U]. |
| L-9 | Attendance week chart runs Monday to Sunday; the Jordan school week is Sunday to Thursday. |
| L-10 | Login page hero metrics show `$` while the school's currency is JOD. |

## What worked well

- The academic year **readiness checklist** ("Cannot activate. Missing: …", with Resolve links) is
  clear and stops a half-configured year from going live.
- Admissions wizard: guardian, students, pricing, review and one agreement; clear error when fees
  are missing; national ID lookup for returning students.
- Fee configuration per grade and year, discount rules and policy tabs.
- Attendance marking is fast (Mark all present, then change exceptions).
- Timetable plans with draft/publish, conflict validation, and a separate **Ramadan schedule**.
- Financial figures hidden by default and every reveal audited.
- Munaxa sign-in links the School account by checked email and enforces two-step verification for
  administrators, as designed.

## Not covered

Mobile apps on a device (no Flutter SDK here), real email/SMS delivery (no mail key locally),
the Control portal running (read code and docs only), payments and receipts, report cards, exams,
transport, library, inventory, JoFotara submission, year-end promotion, Microsoft/Google company
sign-in, student import from a spreadsheet, and anything on AWS Testing (off, as Tamer asked).

## Recommended order of work

1. **C-1 + M-5:** link logins to parent, student, teacher and employee records (admissions and HR
   create or invite the account). Without this the apps show nothing.
2. **C-2 + H-3:** let a school add staff who can actually sign in (School creates or invites the
   Munaxa account; no School password for staff).
3. **H-2:** fix the principal's first sign-in (link to two-step setup, fresh sign-in afterwards, QR code).
4. **H-1:** make "new school" one operator action (sign-in clients as data, no restarts).
5. **H-4, M-1, M-12:** Arabic layout, `dd/mm/yyyy` dates, phone layout.
6. **H-5, M-6, M-7:** setup checklist, default school/campus, grade and timetable templates.
7. **H-6:** teacher app: my timetable, homework, grades, messages; store builds.
8. **M-10:** remove unverified compliance claims and invented figures from the sign-in page.

## Reproduction notes (local only)

- GitHub Packages refused the session token (401), so `@munaxa/*` was built from munaxa-platform
  `fbccf53`, packed, and installed through temporary `pnpm.overrides`; both repositories'
  `package.json` and lockfile were restored afterwards. A stale `.next` cache had to be removed once.
- Identity local settings: `IDENTITY_BASE_URL` must be the origin (`http://localhost:4100`), not
  `…/api/auth`, otherwise discovery advertises `/api/auth/api/auth/...`.
- Test accounts and passwords were local throwaway values; nothing was written outside this
  machine.
