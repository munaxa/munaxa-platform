# Munaxa School: improvements taken from the owner's school-dashboard demo (2 Dec 2026)

Owner request (2 Dec 2026): compare Munaxa School with a school-dashboard demo the owner liked
(pages, motion, APIs, design), and in particular build the message to parents when a student has
not handed in homework. Ideas only: no code, assets, colours or branding were copied. The demo site
blocks automated fetching, so the comparison was made from the owner's phone video of the teacher
side.

Owner rule applied throughout: no new feature unless the owner was asked and said yes.

## Owner decisions

| Time (UTC) | Decision |
| --- | --- |
| 12:05 | Yes: build the missing-homework message to parents. |
| 12:07 | "My feature but with this design, and points 5, 6, 3": demo look on School web, class pages (3), lesson plans week (6), seating plan (5). |
| 12:20 | Seating plan dropped entirely. |
| 12:42 | Merge munaxa-school#55. |
| 12:47 | "Approve waiting": the look is approved and goes to the other screens. Linking lesson plans to the timetable was offered and **not** approved, so it is not built. |
| 13:00 | "Merge all, don't wait for me": reviewed, green School PRs are merged without asking. |

Not picked (not built): Today page, faster register, support list, AI helpers. The absence alert
(the `StudentAbsent` event is never emitted) was raised and got no answer, so it is left as it is [O].

## What was built

| PR | State | What |
| --- | --- | --- |
| [munaxa-school#55](https://github.com/munaxa/munaxa-school/pull/55) | MERGED `0869600` | **Missing homework, parent told.** New `HomeworkHandIn` table (RLS), `GET/PUT /api/v1/teacher/homework/:id/hand-ins`, and a "Who handed in" screen in the teacher app (handed in, late, missing, excused). The first time a student is marked missing, and only once the homework is due in the school's timezone, their linked parents get one bilingual `HomeworkMissing` notification (ACADEMIC, HIGH). It is never repeated for the same homework. |
| [munaxa-school#56](https://github.com/munaxa/munaxa-school/pull/56) | MERGED `3950d3a` | **My classes and lesson plans (School web).** The class page has an Overview tab (students, attendance over 30 days, grade average, missing hand-ins, upcoming homework, latest class messages), plus Students and Grades tabs and quick actions. Lesson plans is the teacher's week, starting Sunday, with add, edit and delete for their own class and subject. New `LessonPlan` table (RLS FORCE), `GET /teacher/classes/:id/overview`, `/teacher/lesson-plans` CRUD. Tinted number tiles and gentle rise/stagger motion on the dashboard and the new pages, all under `prefers-reduced-motion: no-preference`. |
| [munaxa-school#57](https://github.com/munaxa/munaxa-school/pull/57) | MERGED `337eb40` | **The same look on the other screens.** Tinted `SchoolStat` tiles on Students, Finance, Finance collections, My HR, HR dashboard, HR & employees and Fleet. Rounder, softer cards and a lightly tinted table header on every screen. Presentation only. |

Everything uses School teal and the theme tokens, so light, dark and Arabic RTL follow. "Munaxa"
is never translated.

Screens: [dashboard](screens/dashboard.png), [class page in Arabic](screens/class-page-arabic.png),
[lesson plans](screens/lesson-plans.png), [students](screens/students.png),
[finance, dark](screens/finance-dark.png).

## Security reviews (independent, read-only)

**munaxa-school#55, hand-ins and parent message: 0 Critical, 0 High, 1 Medium, 4 Low. All fixed except L-3, which is accepted.**

- M-1 (fixed): if delivery failed part-way, the claim was released and every later save sent the message again. The claim is now kept, and released only when the student has no parent account.
- L-1 (fixed): "missing" was allowed before the due day began in the school's local time. It now uses the school's timezone.
- L-2 (fixed): only active students, and only current guardians with an active account.
- L-3 (accepted): the homework title is teacher-written text in a HIGH push, with no per-teacher rate limit. This is the same reach class messages already have. It is documented in `docs/security/teacher-and-family-access.md`.
- L-4 (fixed): another subject's homework in the teacher's class returns 404, not 403.

**munaxa-school#56, class pages and lesson plans: 0 Critical, 0 High, 0 Medium, 4 Low.**

- L-1 (fixed): the grade average counted a moved pupil's grades from their old class. It now counts only grades given in this class (or with no class recorded), newest first.
- L-2 (accepted): upcoming homework on the overview is class-wide, not limited to the teacher's subject. This matches the access doc and the existing homework list.
- L-3 (fixed): the section id from the URL is now encoded before it goes into API paths.
- L-4 (accepted): admins without a teacher profile see "My classes" and "Lesson plans" in the menu and get a clear "not a teacher" message. This is usability, not a leak.

Passed checks: another class's overview is 403. Lesson plans are limited to the teacher's own plans, classes and subjects (others are 404). Parents and students are refused. RLS uses ENABLE + FORCE with USING and WITH CHECK. Input is capped and validated. No raw HTML.

## Tests

- `apps/api/test/teacher-portal.e2e-spec.ts`: 17 tests pass locally, including "homework hand-ins" (message once, no repeat, other class refused, not before due) and "class pages" (overview of another class refused, parents refused, lesson plan ownership).
- CI was green on #55, #56 and #57 before merge.

## Not done / owner actions

- Nothing deployed. Testing stays off until the owner says start [O].
- The teacher app needs a new build to show "Who handed in" [O when Testing restarts].
- Linking lesson plans to the timetable: offered, not approved, not built.
- The absence alert that is never sent: raised, no answer [O].
