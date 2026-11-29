# Addendum 01: fix confirmation at munaxa-school#39 `8cc6420`

- **Date:** 29 Nov 2026
- **Re-reviewed:** munaxa-school#39 at head `8cc6420` (commit "Scope reports, behavior, class messages, presence, cards and family reach").
- **Type:** read-only re-review. Nothing was pushed to munaxa-school.

## Verdict

**No Critical, High or Medium findings remain.** All of H-1 to H-3 and M-1 to M-5 are fixed [V]. L-1 and L-2 are fixed. L-3 is documented in `docs/security/teacher-and-family-access.md`. There are two new Low findings. `dashboard/overview` for teachers is handled by the School web thread and was not re-checked here.

## How this was checked

- Read the diff `4c6f789..8cc6420`. It covers `teacher-scope.service.ts` (the new `scope()` with teacher and family lists, cached per request) and the reporting, behaviour, homework, grades, announcements, presence, cards and teacher-attendance code.
- Re-ran the original 26 probes unchanged against the new head on local PostgreSQL 16 with RLS. Results are in `supporting/probe-output-8cc6420.txt`.
- Also ran the PR's new `teacher-scope-regressions.e2e-spec.ts`, plus the teacher-portal, presence-transport, academics, communication and parent-portal e2e suites: **55/55 passed** [V].

## Status of each finding

| Finding | Status | Evidence (probe at 8cc6420) |
| --- | --- | --- |
| H-1 reports | Fixed | academic, behaviour and attendance reports contain only the teacher's students (class-B student absent); financial gives 403 to any restricted caller; academic is also filtered to the teacher's subjects |
| H-2 behaviour | Fixed | create and read for a class-B student give 403; delete needs a student in scope and, for teachers, a note they recorded |
| H-3 class messages | Fixed | `GET /announcements` limited to ALL, the caller's group, SECTION items for the caller's or their children's classes, and items they published; class-A parent and teacher A no longer see the class-B message |
| M-1 family reach | Fixed | parent of a class-A student gets 403 on the class-B student's grades, attendance history, behaviour, timeline and class-B homework |
| M-2 presence, transport, timeline, cards | Fixed | timeline and cards for class B give 403; event lists filtered to students in scope; typed-in `studentId` on create is checked (card scans stay open by design) |
| M-3 shared homework | Fixed | edit or delete of homework someone else set gives 403; create in a subject not taught gives 403; attachment upload uses the same rule |
| M-4 shared grade reads | Fixed | list and report return only the teacher's subjects (Art record hidden) |
| M-5 teacher attendance | Fixed | marking another teacher gives 403; the list shows only the teacher's own row |
| L-1 old classes | Fixed | lessons count only from published plans whose semester has not ended (`TeacherSection` still has no year; acceptable) |
| L-2 unlinked teacher | Fixed | `attendance:create` now counts as a teaching permission |
| L-3 lesson number, class teacher | Documented | `docs/security/teacher-and-family-access.md` |

## New Low findings

**L-4. Staff who are also parents lose their school-wide view.** A caller becomes "family" when a Parent or Student profile is linked to the user, even without the Parent or Student role [C]. Family callers are restricted unless they hold `section:manage`, `timetable:manage` or `attendance:configure`. So a Secretary, Registrar, Counselor or Receptionist who is also a parent at the school would see only their own children on the scoped endpoints, such as `GET /students` and behaviour. Principal, VicePrincipal and SchoolAdmin keep full reach. This is a function problem, not a leak: it fails closed.
*Fix:* treat a caller as family only when they hold the Parent or Student role, or only when they hold no staff permission. Alternatively, add a staff permission (for example `student:manage`) to the school-wide list.

**L-5. A teacher who is also a parent can write a behaviour note for their own child** in a class they do not teach. `assertStudents` accepts `familyStudents` for writes as well as reads [C]. Grade writes are still refused, because the subject check is per class. The impact is small.
*Fix:* add a write mode to `assertStudents` that ignores `familyStudents`. `assertSection` already has a read/write mode.

## Not re-checked

- `GET /dashboard/overview` (School web thread).
- `POST /achievements/:id/award` (unrated in report 00).

## Update: head `1b92dff`

L-4 and L-5 are fixed [V].

- **L-4:** family reach now comes only from the Parent or Student role. A linked profile without the role no longer restricts staff.
- **L-5:** `assertStudents` has a `write` mode that ignores `familyStudents`. It is used by behaviour create and delete, typed-in presence and bus events, and grade writes. The other write paths already required a class the caller teaches, through `assertSection` (write) or a `sectionId`.

The same 26 probes give identical results to `8cc6420`. Across the regression, teacher-portal, presence-transport, academics, communication and parent-portal suites, **57/57 tests passed** on local PostgreSQL with RLS.

**No findings remain at Critical, High, Medium or Low.**
