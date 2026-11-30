# School teacher app and teacher-only access (walkthrough H-6, M-8)

Date: 29 Nov 2026. Scope: munaxa-school repository only. Nothing deployed, AWS, Testing and
secrets untouched. Owner instruction (20:47 UTC): "Then yes for that, also fix all issues founded".

**Result: DONE in repo.** munaxa-school#39, squash-merged as `d581fd2` on 30 Nov. An independent security review
(munaxa-platform#231, `2026-11-29-teacher-app-security-review/`) found 3 High, 5 Medium and 3 Low,
then 2 more Low on re-review. All are fixed, and L-3 is documented. The re-review at `1b92dff` says
nothing is open at any severity.

## What was built

### Teacher app (Flutter, `apps/mobile`, teacher flavor)

- **Timetable** tab: the teacher's lessons day by day from the published plan. The current lesson
  is highlighted, and tapping a lesson opens that class with attendance ready for its period.
- **My classes**: each class has Attendance, Homework (set, edit, delete their own) and Grades
  (enter or update a whole assessment for the class, in the subjects they teach) tabs.
- **Messages**: an inbox, a Sent list, and a composer that messages one of the teacher's own
  classes. The class's students and parents get the message in their app.
- **Account**: shows the teacher's name.
- Arabic and English throughout. 10 widget tests.

### Store-ready platform folders [V in CI, O for signing]

- `android/` and `ios/` are committed with three flavors: parent, student and teacher. The app
  ids are `com.munaxa.parent`, `com.munaxa.student` and `com.munaxa.teacher`, and each flavor has
  its own app name and sign-in redirect scheme.
- No keys are in the repository. Android release signing reads `key.properties` or the
  `MUNAXA_ANDROID_*` environment variables, and without them a release build is unsigned.
- CI now builds the teacher Android debug APK on every mobile change.
- **[O] Owner, later:** the Android upload key, an Apple team, and App Links / universal links.
  The steps are in `apps/mobile/RELEASE.md`.

### Server

- `/api/v1/teacher/*` covers the profile, classes, roster, day and week timetable, homework,
  grades, class messages and sent messages.
- A global `TeacherScopeService` decides what each caller may reach:
  - **Teachers** reach the classes they teach: their assignments plus lessons in a published
    timetable whose semester has not ended.
  - **Parents** reach their linked children, and **students** reach themselves. Both come from
    the Parent or Student role.
  - **School-wide staff and other staff** are unchanged.
- The rules are written up in `docs/security/teacher-and-family-access.md`.

## Review findings and fixes

| ID | Finding | Fix |
| --- | --- | --- |
| H-1 | Teachers' `report:read` gave school-wide reports | Reports cover only the caller's students (and their subjects); the financial report is refused |
| H-2 | Behavior create, list and delete were unscoped | Scoped to the caller's students; a teacher deletes only notes they recorded |
| H-3 | Class messages were visible to everyone | The announcements list is filtered by audience, class and publisher |
| M-1 | Parents and students could read any student by id | New family scope on grades, attendance history, behavior, timeline and homework |
| M-2 | Presence, transport, timeline and cards were open to teachers | Lists filtered, ids checked; card scans stay open, typed-in students are checked |
| M-3 | Shared homework skipped the subject and own-homework rules | Subject check; update, delete and attachments only on homework the teacher set |
| M-4 | Shared grade list and report showed all subjects | Filtered to the teacher's subjects |
| M-5 | Any teacher could mark another teacher's attendance | Own row only, for both mark and list |
| L-1 | Old timetables never stopped granting classes | Plans of ended semesters no longer count |
| L-2 | `attendance:create` without a profile was unrestricted | It now counts as teaching (sees nothing until linked) |
| L-3 | Any lesson number; class teacher may overwrite grades | Documented as accepted limits |
| L-4 | A staff member with a parent profile lost their staff view | Family reach only from the Parent/Student role |
| L-5 | A teacher-parent could write for their own child | Family reach is read-only |

The dashboard overview, which is also open to teachers, belongs to the School web thread and has
been passed to it.

## Evidence

- Local run on PostgreSQL with RLS:
  - API typecheck, lint and format are clean, and all 539 unit tests pass.
  - Full e2e: 366/367 at `8cc6420`. The one failure, a password-reset rate-limit test, also fails
    locally on the unchanged branch and passes in CI.
  - The new regression suite `apps/api/test/teacher-scope-regressions.e2e-spec.ts` passes 11/11.
    It is built from the reviewer's 26 probes.
- Flutter: analyze shows infos only, and the 10 widget tests pass.
- CI on the merged head: all jobs green, including the Android teacher build (run 46313437376 on head `1b92dff`).
- Android build fix: `sentry_flutter` was unused and pinned Kotlin language 1.6, which AGP 9
  rejects, so it was removed.

## Owner actions

None needed now. Store releases later need the upload key and an Apple team (see
`apps/mobile/RELEASE.md`). Deploying this to Testing follows the usual School image path and
needs a separate yes.
