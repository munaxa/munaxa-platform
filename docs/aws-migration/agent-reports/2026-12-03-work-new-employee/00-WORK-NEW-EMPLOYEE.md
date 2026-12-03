# Work: New employee in three steps, and why Recruitment and Onboarding showed nothing

**Date:** 3 Dec 2026 · **Thread:** Design the Work hiring flow · **Owner:** Tamer
**Code:** [munaxa-work#108](https://github.com/munaxa/munaxa-work/pull/108), MERGED `022183f` (after #106) · **Deployed:** by the Testing thread's update

## 1. What the owner reported (3 Dec, 15:26 Amman)

> In onboarding nothing can be added, also joiners have API issue, in recruitment also I can't add anything or click. Let's think together: when we want to hire a new employee what are the steps and how can we reflect it into the system.

## 2. Diagnosis (evidence)

| Screen | Finding | Evidence |
|---|---|---|
| Recruitment | Not a bug. The admin screen was built **read-only**: it lists requisitions, vacancies, candidates and the pipeline, but has no buttons or forms. The Recruitment API supports every write (requisition submit and decide, vacancy publish, candidates, application stages, interviews, offers, hire saga ADR-0046). | `apps/admin/src/app/recruitment/page.tsx` header comment ("It offers no control"); `packages/modules/recruitment/src/api/*.controller.ts` |
| Onboarding | Not a bug. Also read-only by design ("It is read-only ... the write screens are Phase 18/19's"). No onboarding plans ship, and the hire does not start an onboarding by itself (reconciliation, ADR-0050). | `apps/admin/src/app/onboarding/page.tsx`, ADR-0050 |
| Joiners "API could not be reached" | The screen shows this one message for any non-200 answer. The Work API log group `/munaxa/nonprod/work-api` shows **no request to `/api/v1/onboarding/*` at all on 3 Dec**. The last request of the owner's session was at 12:23 UTC, and Testing was stopped at 12:25 UTC for a restart. So the message was almost certainly the outage, not a fault. To recheck after the restart. | CloudWatch Logs FilterLogEvents, read-only, AWS MCP |
| HR "give login" (seen in the same logs) | 3 × 503 `Role administration is not set up` at 11:23 UTC. Identity answered 404 `ORGANISATION_API_DISABLED`: the running task definition `munaxa-nonprod-identity:16` had `IDENTITY_ORGANISATION_API=disabled`. Already fixed on main by munaxa-platform#326 (12:22 UTC) and applied by the restart. | Identity log group, ECS DescribeTaskDefinition (env names only) |

## 3. The hiring flow agreed with the owner

Proposed eight steps (job request → job post → candidates → interviews → offer → hire → joiner checklist → first-day login). The owner compared this with MenaITech (MenaME is its self-service app; its HR side creates the employee file, then the job). **Owner decision (15:44 Amman):** the simple way is better, as steps 1, 2, 3. Recruitment stays a separate module for later. **Owner request (15:56):** inside the job step, a pop-up to add a position that does not exist and assign it to the new employee.

## 4. What was built (munaxa-work#108)

One screen, **People → New employee** (`/people/hire`), in three steps. Each step commits before the next, so a later refusal never loses what was saved:

1. **Personal details:** name in English and Arabic, person number, date of birth, national ID, nationality, work email, mobile.
2. **Job:** type, start date, contract, weekly hours, employee number, department, position, manager, "they have started work" (starts the job and activates the person). **+ New position** pop-up (browser popover, no script): adds the position and comes back with it chosen and the job form kept. Shown only with `organization.position.manage`.
3. **Pay and login:** basic salary (waits for the payroll approver, as before), and the login by email or by employee number. With no email, the setup code is given at once and shown once on the summary.

It reuses the same API calls as Add a person, Give someone a job, Salary and Employee login. There is no API, migration, Identity or permission change, so no separate security review was requested. Add a person now also records nationality.

Screenshots (English and Arabic, mock data): `/mnt/project-files/designs/2026-12-03-work-new-employee/`.

## 5. Verification

- Local: Work admin installed against `@munaxa/platform` 1.6.1 built from source. Admin typecheck and lint are clean, and **81 test files / 951 tests pass**. New tests: `hire/actions.test.ts` (9) and `hire/position-actions.test.ts` (4).
- CI on the merged head `f36ccb5`: all five checks green (lint, typecheck, test, build; images; mobile; standards; product isolation).

## 6. Open items

- Recruitment and Onboarding admin screens remain read-only. Making them usable is a separate owner decision.
- In Arabic, the top-bar breadcrumb on People pages reads "الموظفون / الموظفون" (group and screen share a name), which gives a React duplicate-key warning. This predates this PR, and the file is being changed by munaxa-work#106.
- New owner request (16:07 Amman): salaries visible only to a dedicated role. Moved to its own thread, "Restrict salaries to a dedicated role". Step 3's salary field must follow that role once it exists.
