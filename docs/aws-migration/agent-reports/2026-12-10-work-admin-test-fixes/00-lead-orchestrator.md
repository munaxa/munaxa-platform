# Work admin fixes from the owner's 10 Dec test, Hiring add and edit, Growth out of the menu

Date: 10 Dec 2026. Thread: "Fix Work admin issues from today's test".
Code: [munaxa-work#150](https://github.com/munaxa/munaxa-work/pull/150) (branch `claude/project-thread-lrr7hp`, from main `139f9bc`). Not deployed.

## The ask

Tamer, 12:24 UTC: 13 items from the Work admin website, "Fix these first then i will continue". At 12:30 UTC, on the Hiring and Growth question: "Build hiring and remove growth".

## Result per item

| # | Owner's words (short) | Result |
|---|---|---|
| 1 | Logo in left menu white, no white background | Done: transparent tile, logo drawn white on the maroon rail |
| 2 | Home "Get started" not reasonable (company setup is rare) | Done: shown only while the company has no job yet (`/employments` total 0) |
| 3 | "Needs your decision" does not show his approvals | Done: cause was that it read only Workflow approvals, while leave and claims never go through Workflow. Now it also reads the company-doctor and HR leave queues, HR claims and the team's leave and claims (each only when the reader holds the permission), removes duplicates, newest first |
| 4 | Approvals tab counts all zero | Done: same cause; the waiting count adds those items and the Approvals page lists them in "Leave and claims waiting" |
| 5 | All employees drop-downs look wrong when open | Done: platform Combobox (styled, searchable) |
| 6 | Employment tab shows a UUID under history | Done: the history section (first job's history, with IDs) removed from the list page. The admin redesign thread also replaces this page |
| 7 | People > Organisation duplicates Settings > Company structure | Done: Organisation is a button on Company structure, not a menu line |
| 8 | Nothing can be added under Hiring | Built (owner: "Build hiring"), see below |
| 9 | Onboarding lists UUIDs | Done: names and employee numbers; checklist names |
| 10 | Exceptions show 50 of 116, no next page, filter, 100 a page, sort | Done: pages, 25/50/100 a page, order newest/oldest/most serious, filter by kind or person. API `GET /attendance/exceptions` gains `order` |
| 11 | Reem's sick leave goes to her manager, skips the company doctor | Not a code fault: the demo "Sick leave" type's rule has steps Manager then HR (set 7 Dec). Fix in Leave > Leave setup > Sick leave rule: Company doctor, then Manager, then HR; and someone needs the company doctor role. Told the owner |
| 12 | Balances show 50 of 54, no next page | Done: pages, 25/50/100, filter by leave type or person |
| 13 | Nothing can be added under Growth ("remove growth") | Done: Performance, Career, Learning out of the admin menu. Pages, data and API kept, so it can come back. The job page's "Growth" tab (career and learning read-outs) is unchanged |

## Hiring (item 8)

All writes call the existing Recruitment and Onboarding APIs as the signed-in person.

- Hiring page: "New job opening" (job, department, how many, reason, asked by, hiring manager, wanted from) and "Add a candidate" (name EN/AR, email, mobile, source, optional advert to apply to), each in a fold.
- Job opening page: send for approval, approve or turn down, advertise (title and text EN/AR, closes on; publishes at once and marks the opening recruiting), stop an advert, close (filled) or cancel.
- Application page: move to a step, turn down with a reason, candidate withdrew; make an offer (start date, answer by, job type; goes straight for approval), approve the offer, give it to the candidate, accepted or declined; Hire (start date, job type).
- Onboarding: start onboarding for a job with a checklist, move it on (before first day, under way, completed), a page per joiner with Done / Not needed per task; new checklist, add or remove tasks (title EN/AR, kind, joiner/manager/HR, days from the first day, required), publish, change tasks later.
- API fix found on the way: the hire needs a person number for a candidate who is not yet a person, but `HireCandidateBody` could not carry one, so every such hire was refused (`person_number_required`). `personNumber` (optional, code pattern) added; the admin generates it like New employee does.
- `loading.tsx` removed from the three recruitment routes (pages with save buttons may not have one).

## Self security review

0 Critical, 0 High, 0 Medium.

- Every write goes through the API with the caller's token; the API checks permissions. The admin only hides forms the reader lacks.
- Codes sent from forms come from fixed lists; others are replaced. Path segments are URL-encoded.
- Exceptions `order` maps to a fixed SQL clause per value, never request text; unknown values fall back to newest.
- List paging bounded (sizes 25/50/100, page >= 1, filter values <= 100 characters).
- Low L-1: a recruiter can name any employee as "asked for by" on a job opening (as the API already allowed). Accepted.
- Info: whoever holds `recruitment.hire` can now give the new person's record number through the API (People still checks it is unique).

## Checks

Admin tsc, eslint, prettier, check-standards, localization, architecture, dependencies clean. New tests: waiting queue, list controls, onboarding task body, hiring actions, exception order. Admin tests in the touched areas: 53 files, 500 tests pass. Attendance module 140, recruitment module 54, API recruitment and attendance specs pass. OpenAPI regenerated.

## Coordination

Other threads working in parallel were told the file lists: "Redesign the Work admin website" (rebuilds the Employment list and Attendance Exceptions look on top of this; Employment history removal overlaps harmlessly) and "Let employees ask HR to fix missed punches" (attendance module, different files).

## To deploy (when Tamer asks)

Work API and admin image only. No migration, no role change, no new APK.
