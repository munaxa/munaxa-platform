# Work: one employee page (design only) - 22 Dec 2026

Thread "Put each employee on one page". Owner (Tamer) asked why a Work employee has two pages
(Profile and Job), and reported on Connector Test 101 (AMCO101, Testing): "I can't give him another
job while he has a job, also his job doesn't display on his profile", and "jobs will be with
position and department, not like AMCO101". No code changed; nothing deployed.

## Findings (from munaxa-work main e0177bd, read only)

1. **Two pages by design.** `/people/<id>` (Profile: name, photo, contacts, address, emergency
   contact, salary history) and `/employment/<id>` (Job: placement, contract, attendance, leave,
   documents, letters, assets, payroll profile). The employee number belongs to the employment
   record, so clicking it opens the Job page.
2. **The job is shown only as a number on the profile.** The "Jobs" box
   (`apps/admin/src/people/manage-person.tsx`, `JobsTable`) lists each job by its employee number
   (AMCO101), a state and the sign-in, with no position or department. The side card
   (`people/person-card.tsx`) shows position and department only as a small grey line, and the
   details sit behind "Open job". Test data is complete: the loader
   (`tooling/testing-data/load-connector-test.mjs`, work#191) gave AMCO101 an active permanent
   employment and a primary assignment (Operations Coordinator, Operations, from 1 Feb 2020).
3. **"+ Another job" is offered when it can never work.** `ManagePersonSection` shows
   "+ Another job" while a job is running, but the Employment API refuses a second job that has not
   ended (409, `employments.controller.ts`: "This person already has an employment that has not
   ended"). So the button is a dead end. Owner confirms nobody has two jobs.

4. **Owner's screenshot (13:17 UTC) confirms** the card shows "Operations Coordinator · Operations",
   AMCO101, and an "Open their job" button. It also shows the person as "New, not yet active" with
   an Activate button: the connector test loader activated the employment but left the person
   record as a draft. Test data only; HR can press Activate.
5. **Person number** (amco-p-101) is Work's internal number for the person record, not the national
   ID. National IDs are kept separately as person identifiers. The design leaves the person number off.
6. **Job description.** Owner wants the job description, written once on the position (the job
   profile), shown on the employee's page. The Organization API already stores a position
   `description` (English and Arabic), but the admin website has no field to write it and the demo
   positions have none. The design shows it read only on the Job tab.

7. **No way to change national ID, date of birth or nationality after hiring.** They are only typed
   in on "New employee"/"Add person" (`people/person-writes.ts`). The API already supports changing
   them (`PATCH /people/:id` amend for date of birth, place of birth, gender, marital status;
   `POST/PATCH /people/:id/identifiers` for national ID), but the admin website has no form. The
   design adds Change buttons for both on the Personal tab.

## Proposed design (owner to approve before any build)

Design canvas: https://claude.ai/artifact/TQAQMaT2SbND9hqFzKbtJR

- One employee page. Name, photo and employee number all open it; no separate Job page, no
  "Open job" button.
- Side card: photo, name (English and Arabic), position, department, status, employee number,
  start date, contract, work e-mail, Roles and access, End this job.
- Folder tabs: Personal, Job, Attendance, Leave, Pay (salary viewer role only), Documents, More
  (login and roles, relations, training, audit).
- Job tab: the job named as position and department, never as a number; history rows (hired,
  promotions, transfers, a past period before a rehire).
- Job description from the position on the Job tab; changing the position brings its description.
- Owner 13:29 UTC: the Add/Change position form (Settings, Company structure, Positions) gets a large
  Job description box (English and Arabic, paste allowed); it shows, read only, on every holder's Job tab (owner 13:30 UTC: never typed per employee, it comes from the position).
- Every box on every tab has its own Change button opening a side panel (Save, Cancel): all employee
  information is changed on this one page. Today it is split: contacts, address, emergency contact and
  name on the Profile page; department, position, manager, contract, leave, attendance, documents and
  pay setup on the Job page.
- Owner (13:21 UTC): drop the person number. Work generates it; no screen shows or asks for it (today
  the "Add person" form still requires it, `people/person-fields.tsx`).
- No "Another job" button. "Rehire" appears only after the job has ended.

## Hiring information on the Personal tab (owner 13:26 UTC: "add all required hiring information")

Six boxes, each with Change. "Stored" = Work's People/Payroll already keeps it (mostly no admin form
today); "new" = needs new server fields.

| Box | Fields |
| --- | --- |
| Identity | full name EN/AR (stored), mother's name (new), date and place of birth, gender (stored), nationality, national number (stored as identifier) |
| Family | marital status (stored), spouse name (new), number of children (new), children name + birth date (new), family book given, dependants exemption, disability count (stored in the Jordan tax profile) |
| Contact | mobile, personal and work e-mail, home address, emergency contact (stored, already editable) |
| Social security, tax and bank | social security number (new), SSC category, insured before 1 May 2010, tax residency (stored), bank and IBAN (stored) |
| For non-Jordanians | passport, work permit, residence permit numbers and expiry (stored as identifiers with expiry) |
| Education and background | education, experience, certificates, languages (stored), military service for Jordanian men (new) |

Work permit and residence permit come from the Ministry of Labour rules for non-Jordanian workers
(https://mol.gov.jo/EBV4.0/Root_Storage/EN/EB_Info_Page/Comprehensive_Guide_for_issuing_work_permits_9-6-2026.pdf).
Religion and blood type are left out on purpose (sensitive, not needed for payroll or SSC).

## Status

Waiting for the owner's OK on the design. Building it is a change to existing screens, not a new
feature, but per owner rule nothing is built until he says yes.
