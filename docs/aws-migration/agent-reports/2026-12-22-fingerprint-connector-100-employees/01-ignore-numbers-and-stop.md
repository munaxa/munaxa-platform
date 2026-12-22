# Addendum 01, 22 Dec 2026: ignore numbers that are not employees, site name on punches, Testing stopped

## Owner asks [V]

- 16:03 UTC "Can i delete them?" (punches waiting for numbers that match nobody), then 16:05 UTC "I need
  it because maype i added the employees for 3rd party and i dont need their attendance on work".
- 16:29 UTC "Better than offline tag can we use the site name thaAt the punch came from?"
- 16:14 UTC "You can stop testing am finished"; 16:31 UTC "When finish deploy all and merge", then
  "Dont atart" (do not start Testing again).
- 16:31 UTC "Also add an wmployee with number amco282": waits for the next Testing start [O].

## Built: [munaxa-work#195](https://github.com/munaxa/munaxa-work/pull/195), merged 804d859 [V]

- Work admin, Attendance > Fingerprint devices: **Ignore** on each number that matches nobody; a new
  **Ignored device numbers** list with **Stop ignoring**. Needs `attendance.policy.manage`.
- API: `PUT` / `DELETE /api/v1/attendance/fingerprint/unmatched/:id/ignore`. Punches of an ignored
  number are answered `ignored`; the connector drops them from its queue on the site computer.
  Connectors already installed (1.0.x) finish every answer except `unmatched`, so they drop them too:
  no connector update is needed on the site. A number that later matches an employee is recorded
  for that employee again (matching wins).
- Connector: counts `ignored` in its sync line, shows "Ignored in Munaxa Work" on its Employees page
  and no longer counts those as a problem; an answer it does not know is now kept, not dropped.
- Punches list: a fingerprint punch shows its **site name** (the connection key's name, already
  stored on each punch) instead of "Captured offline", under `attendance.event.read` like the device.
  Other offline punches keep the label.
- Migration `20261222160000_fingerprint_ignored_numbers`: `ignored_at`, `ignored_by` on
  `attendance_device_unmatched`. Applied on Postgres 16 after all Work migrations; every fingerprint
  SQL statement prepared without error.
- Checks: connector tests 32/32 (2 new), API spec 2 new cases, admin render test 1 new, CI green.

## Sync result before the stop [V]

Counts only. After the 14:02 UTC sync (41 recorded, 5 merged), the connector synced every 15 minutes
until 16:18 UTC with no errors and no new AMCO punches; numbers waiting with no employee grew from
660 to 694 (the site's own people still clocking).

## Testing [V]

- Stopped at the owner's ask: `aws-session` down [51107945346](https://github.com/munaxa/munaxa-platform/actions/runs/51107945346) success (~16:29 UTC). Not started again (owner: "Dont atart").
- Testing's task definitions moved to every merged build while down; nothing started (0 services):
  Work `804d859` (incl. work#194, #195), Docs `166c468` (docs#214; its main CI had failed once on a
  browser screenshot error, re-run once, passed, then published), School `5874fb3` (#73-#75),
  Identity `4b75401`, Control `cef2bed`. Deploy runs [51123284300](https://github.com/munaxa/munaxa-platform/actions/runs/51123284300) and
  [51129835157](https://github.com/munaxa/munaxa-platform/actions/runs/51129835157). The next `up` runs the migrations, including Work `20261222140000_person_family`
  (work#194) and `20261222160000_fingerprint_ignored_numbers` (work#195), and School #75's table drop.

## Next start [O]

- Add AMCO282 with full details: `load-connector-test.mjs` with `FIRST=282 LAST=282` (needs the
  loader secret restored and the loader account's two-step reset, as on 22 Dec).
