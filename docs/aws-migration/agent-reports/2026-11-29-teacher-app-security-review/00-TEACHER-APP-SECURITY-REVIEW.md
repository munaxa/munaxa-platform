# Teacher app access security review (munaxa-school#39)

- **Date:** 29 Nov 2026
- **Reviewed:** munaxa-school#39 at head `4c6f7891c8299f8dc8b0abad6ff4115f5a1f4fcc` (H-6 teacher app, server-side M-8 teacher scoping)
- **Type:** independent, read-only review. The PR was not modified or merged. Nothing in AWS or Testing was touched.
- **Question:** can a teacher reach any class, student, grade, homework or message outside the classes and subjects they teach? Do school-wide staff, parents and students keep their old access?

## Verdict

**The new `/api/v1/teacher/*` routes are correctly scoped, and so are the five shared endpoints the PR changed (attendance, homework, grade-records, sections, students). But a teacher can still reach other classes' students through endpoints the PR did not touch, and the PR's new class messages can be read by every parent, student and teacher in the school.**

3 High, 5 Medium, 3 Low. One High (H-3) is introduced by this PR. The rest exist on `main` today, but they mean the M-8 promise ("a teacher sees only their own classes") is not yet true across the API.

School-wide staff, parents and students keep exactly their old access [V]. For parents and students that old access is itself too broad (M-1).

Labels: **[V]** verified by a live probe or test, **[C]** confirmed by reading code.

## How this was checked

1. Read every server file the PR changes (`teacher-portal/*`, `teacher-portal/scope/teacher-scope.service.ts`, and the changes in the attendance, homework, grade, section and student code), the role-to-permission map (`packages/domain/src/role-permissions.ts`) and the permission guard.
2. Listed every controller route that needs a permission the default **Teacher** role holds, and checked each one for teacher scoping.
3. Ran the PR's own `teacher-portal.e2e-spec.ts` against local PostgreSQL 16 with RLS, set up like CI: **12/12 passed** [V].
4. Wrote a probe spec with the same fixture (teacher A teaches Mathematics in class A and Science in class C; teacher B is class teacher of class B; one parent of a class-A student) and made 26 requests against class-B data. The spec and its raw output are in `supporting/`. The probe file was deleted from the School checkout afterwards. Nothing was pushed to munaxa-school.

## What is correct [V]

- **`/teacher/*`:** every route resolves the Teacher profile from the signed-in user and checks the class against `TeacherSection` plus PUBLISHED timetable lessons. Routes cover classes, roster, timetable, homework, grades and messages. Other classes get 403. An unlinked teacher, an admin or a parent gets 403 on `/teacher/classes`. Homework can be changed only by the teacher who set it. Grades can be saved only in a subject the teacher teaches there, and only for students in that class, all or nothing.
- **Shared attendance:** bulk, QR, current-class, list, summary and history all check the class. Bulk also checks that every student is in the named class.
- **Shared sections and students:** lists are filtered to the teacher's classes. `GET /sections/:id` of another class gives 403.
- **Shared grade writes:** single and import both check the student's class and that the teacher teaches the subject there.
- **Old access kept:** callers holding `section:manage`, `timetable:manage` or `attendance:configure` are not restricted (SchoolAdmin, Principal, VicePrincipal). Callers with no Teacher profile and no `homework:manage`/`grade:import` are also not restricted (Counselor, Secretary, Receptionist, Parent, Student). The PR's e2e and the probes show admins and parents get the same answers as before.
- **Tenant isolation:** every query runs through `TenantRepository.run` with RLS, so nothing here crosses schools.

## Findings

### High

**H-1. Teachers can read school-wide per-student reports: academic, financial, behaviour and attendance.** [V]
The Teacher role holds `report:read` (`packages/domain/src/role-permissions.ts`, Teacher block). `GET /api/v1/reports/academic`, `/financial`, `/behavior` and `/attendance` (`apps/api/src/reporting/reporting.controller.ts`) return one row per student, with name, for the whole school, or for any `sectionId` the caller passes. The financial report includes each student's charges and payments. Probe: teacher A got 200 on all four, and every response included the class-B student. `GET /dashboard/overview` is also 200 for teachers.
*Fix:* remove `report:read` from the default Teacher role, or apply `TeacherScopeService.allowedSectionIds()` in `ReportingService`. Teachers should never get `financial`.

**H-2. Teachers can read, create and delete behaviour records for any student.** [V]
`BehaviorService.create`, `listForStudent` and `remove` (`apps/api/src/academics/behavior/behavior.service.ts:11,27,31`) have no teacher scoping. The Teacher role holds `behavior:manage` and `behavior:read`. Probe: teacher A created a NEGATIVE behaviour log on the class-B student (201), read that student's behaviour history (200), and deleted the log (204). A teacher could also delete logs written by a counselor or another teacher.
*Fix:* `teacherScope.assertStudents([studentId])` on create and list. On delete, check the log's student, and let a restricted teacher delete only logs they recorded.

**H-3 (introduced by this PR). Class messages to one class can be read by every parent, student and teacher in the school.** [V]
`POST /teacher/messages` stores the message as an `Announcement` with `audience: 'SECTION'` (`teacher-portal.repository.ts`, `createClassMessage`). `GET /api/v1/announcements` (`announcement.service.ts:43`) returns the latest 100 announcements in the tenant, unfiltered, to anyone with `announcement:read` (Teacher, Parent, Student, Secretary). Probe: teacher B messaged class B; the class-A parent and teacher A both saw it in `GET /announcements`. Admin section announcements already had this exposure, but the teacher app makes per-class messages routine.
*Fix:* filter `GET /announcements` by audience. Show SCHOOL-wide items to everyone. Show SECTION items only to that section's students, the parents of those students, its teachers, and school-wide staff. Or keep class messages out of the general list.

### Medium

**M-1 (exists on main, not changed by the PR). Parents and students can read any student's grades, attendance, behaviour, presence timeline and any class's homework, if they know the id.** [V]
The shared endpoints check only the permission, not whose child it is. Covered: `GET /grade-records?studentId=`, `/attendance/students/:id/history`, `/behavior?studentId=`, `/students/:id/timeline`, `/homework?sectionId=`. `TeacherScopeService` returns `null` (no limit) for parents and students, so the PR keeps this unchanged. Probe: the class-A parent got 200 on all five for the class-B student and class. Ids are random UUIDs and parents cannot list students or sections, which is why this is Medium and not High. Any id that leaks (a shared screenshot, a URL, a past link) is enough.
*Fix:* in the same scope service, limit Parent callers to their linked children (`ParentStudent`) and Student callers to themselves. Or refuse these shared endpoints to Parent and Student and use the parent and student portal routes instead.

**M-2. Teachers can see gate, bus, timeline and card data for every student.** [V]
`GET /presence/events`, `GET /transport/events`, `GET /students/:id/timeline` and `GET /cards?studentId=` are unscoped. The Teacher role holds `presence:read`, `transport:read`, `attendance:read` and `card:read`. Probe: all 200 for teacher A against class B. `POST /presence/events` and `/transport/events` (`presence:create`, `transport:create`) are also open to teachers for any student [C].
*Fix:* scope by `allowedSectionIds()`, or take these permissions off the default Teacher role. The walkthrough's M-8 already noted teachers see "Presence & gate" and "Student cards".

**M-3. The shared homework endpoints skip the teacher app's rules.** [V]
`HomeworkService.update` and `remove` (`homework.service.ts:51,62`), plus the attachment routes, check only that the homework is in one of the teacher's classes. They do not check who set it. `create` does not check the subject. Probe: teacher A changed an admin-set Art homework in class A, including its subject (200), deleted it (204), and created homework in class A for Art, a subject teacher A does not teach there (201). `/teacher/homework` refuses all three.
*Fix:* use the same rules as `TeacherPortalService.requireOwnHomework` and `requireMySubject` in `HomeworkService` when the caller is restricted.

**M-4. Shared grade reads show a teacher every subject of their students.** [V]
`GradeService.list` and `report` (`grade.service.ts:47,121`) check only the class. Probe: teacher A (Mathematics in class A) read the class-A student's Art grade through `GET /grade-records?studentId=` and `GET /grade-records/students/:id/report`. `/teacher/classes/:id/grades` correctly limits this to the teacher's subjects.
*Fix:* when the caller is restricted, filter records to `subjectsBySection` (a class teacher, `anySubject`, keeps all). Or decide on purpose that homeroom-style visibility is wanted, and write that down.

**M-5 (exists on main). Any teacher can mark any other teacher's staff attendance.** [V]
`POST /api/v1/attendance/teachers` (`teacher-attendance.service.ts:11`) accepts any `teacherId` from a caller with `attendance:create`. Probe: teacher A marked teacher B ABSENT (200). That record feeds substitution and availability.
*Fix:* restricted teachers may mark only themselves, or need a separate staff-attendance permission.

### Low

**L-1. Old classes are never dropped.** A teacher's classes include `TeacherSection` rows, which have no year or end date, and lessons in any PUBLISHED plan. Publishing archives only plans of the same semester, so last semester's or last year's published plans keep granting access until someone archives them [C].
*Fix:* count only plans of the current semester or academic year, and give assignments a year.

**L-2. The "unlinked teacher" check depends on two permissions.** `allowedSectionIds()` (`teacher-scope.service.ts:107-112`) treats a caller as a teacher only when a Teacher profile is linked or the caller holds `homework:manage` or `grade:import`. Schools can re-permission roles (`role:manage`). A custom role with only `attendance:create` and no profile is unrestricted school-wide, which is the original M-8 problem. Giving a teacher `attendance:configure` also lifts every grade and homework limit [C].
*Fix:* treat holding `attendance:create` without a school-wide permission as restricted too. Document which permissions make a caller school-wide.

**L-3. Inside their own class, a teacher can mark attendance for any lesson number, not only lessons they teach,** and a class teacher (`subject` null) can write grades in every subject, overwriting subject teachers' entries [C]. This is likely intended. Confirm and document it.

### Not a finding

- The probe labelled "POST achievements award" actually sent `GET /achievements` and got 403, because Teacher lacks `achievement:read`. `POST /achievements/:id/award` (`achievement:manage`, held by Teacher) is unscoped by code reading. It only adds a badge, so it is not rated.
- Subject matching is case-insensitive in the check and exact in storage. A case variant creates a new record and cannot overwrite another subject's grades.

## Recommended order

1. H-3 before the teacher app ships, since it is new with this PR.
2. H-1 and H-2: small permission or scope changes.
3. M-1 to M-5 together, using the existing `TeacherScopeService` pattern plus a parent/student variant.
4. Lows when convenient.

None of this needs AWS, Testing or owner action. Fixes are repo-only and fall under the standing merge rule.

## Supporting files

- `supporting/teacher-scope-probes.e2e-spec.ts.txt`: the probe spec (the PR's e2e fixture plus 26 probes).
- `supporting/probe-output.txt`: raw probe results (HTTP status and what was seen).
- Environment: PostgreSQL 16 and Redis local, migrations and `infra/postgres/app-role.sql` applied as in CI, app role `munaxa_app` (NOBYPASSRLS). The @munaxa packages came from local `pnpm pack` of munaxa-platform main, because GitHub Packages refuses this session. School `package.json` and the lockfile were restored afterwards.
