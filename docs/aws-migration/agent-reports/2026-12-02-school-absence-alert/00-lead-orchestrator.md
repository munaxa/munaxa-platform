# Munaxa School: absence alert to parents fixed (2 Dec 2026)

Owner request (Tamer, 2 Dec 2026 14:03 UTC): "Fix absence alert". This fixes an existing feature; it adds no new screens or settings. Testing (AWS nonprod) was not touched.

## What was wrong [V]

School already had the `StudentAbsent` notification event (ATTENDANCE, HIGH) and its English/Arabic message in `apps/api/src/communication`. No code ever emitted it. `StudentAttendanceService.bulkMark` (the teacher app's online and offline marking) and `markByQr` saved the marks and stopped, so parents were never told. Found with `grep -rn StudentAbsent apps/api/src`: the only hits were the event list, the template and its test.

## The fix: munaxa-school#58 [V]

PR: https://github.com/munaxa/munaxa-school/pull/58 (head `849c260`). It follows the missing-homework message from munaxa-school#55.

- After marks are saved through `POST /api/v1/attendance/students/bulk` or `/qr`, each student marked ABSENT has their parents sent one `StudentAbsent` notification, in English and Arabic (the Arabic body now uses the Arabic name).
- The alert goes out only for today, in the school's own timezone. Back-filled, corrected or future days send nothing.
- Parents get one alert per student per school day, however many class periods are marked absent. New column `StudentAttendance.parentNotifiedAt` (migration `20261202150000_student_absence_alert`). The claim is taken under a per-student, per-day advisory lock, so re-syncs, corrections and concurrent saves never send twice.
- Only active students are alerted, and only to current guardians with an ACTIVE account. If a student has no parent account, nothing is claimed, so a later absent mark that day can still reach a newly linked parent.
- Only a student whose class is the marked class is alerted. This covers school-wide staff, who could name any student.
- A delivery failure is logged and never fails the attendance save. If nobody was reached, the claim is given back.
- Who can mark attendance is unchanged.
- The access rules are in `docs/security/teacher-and-family-access.md`.

## Tests [V]

CI run 46899473063 on `849c260`: all jobs green. API unit tests: 571 passed. API e2e: 419 passed, including the new "absence alert to parents" cases in `apps/api/test/attendance.e2e-spec.ts`:

- an alert is sent once, with the correct English and Arabic text
- no repeat on re-sync, correction or another class period
- nothing for past days, or for present, late or excused marks
- a student with no parent account gets an alert once a parent is linked (also tested with a QR mark)
- nothing for withdrawn students
- nothing for a mark filed under another class

## Independent security review [V]

A separate reviewer read the change. It found 0 Critical, 0 High, 2 Medium and 4 Low.

- **M-2:** school-wide staff could file a mark under another class and alert that family. **Fixed:** only students of the marked class are alerted.
- **L-1:** a failed timezone lookup failed the save after the marks were stored. **Fixed:** the alert is skipped and logged instead.
- **L-2:** a dispatch that reached nobody kept the claim. **Fixed:** the claim is given back.
- **L-4:** the status test used a student with no parent, so it could not fail. **Fixed:** it now uses a student with a parent, and an other-class test was added.
- **M-1, accepted:** the alert goes out on the first absent mark, with no delay and no follow-up if the mark is corrected. The missing-homework message works the same way. This is documented.
- **L-3, accepted:** absent students are processed one by one inside the request.
- **Info:** a QR mark with no date uses the UTC day. This was already the case before this change.

The reviewer confirmed that the code keeps each school's data separate (RLS), that the lock scope is safe, and that the message contains only the student's name and the date.

## Status

- [O] munaxa-school#58 is green and mergeable. The merge was refused by this session's automatic permission check, so it waits for Tamer's explicit go-ahead.
- Not deployed. Testing stays off. When Testing starts, the School API image needs re-pinning and the new migration runs with it.
