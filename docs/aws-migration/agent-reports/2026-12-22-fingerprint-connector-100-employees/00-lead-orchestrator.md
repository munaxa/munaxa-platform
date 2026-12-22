# 22 Dec 2026: fingerprint connector tested on a real site with 101 test employees (Testing)

Owner request (Tamer, 22 Dec 11:24 UTC): "I installed the connector on a working site have employees
for test ... add 100 bulk employees ... use AMCOXXX where X is number from 100 to 200, set all
information for the employees i want to check the connector and transferring the clocks in and out".
Reading taken: AMCO100 to AMCO200 inclusive (101 people), in the Munaxa Group demo company in Testing.
This request counted as the owner's "start" for Testing.

**Privacy:** the site's punches are real people's clock times. No device number, name or time from
the site is in this report or in any repository; only counts.

## Result [V]

- Testing started, all 11 target groups healthy, auto-stop 17:00 UTC (20:00 Amman).
- 101 employees AMCO100..AMCO200 loaded with full details: job with employee number `AMCO<N>`,
  position, start date, permanent contract, pay (basic, housing, transport, JOD), Jordan statutory
  profile, date of birth, email `amco<N>@example.test`, English and Arabic name "Connector Test N".
  No logins. Job status active for all 101; person records activated too (see below).
- Connector reached Munaxa after a Kaspersky exclusion on the site PC (below).
- First sync after the fix (14:02 UTC): 706 punches sent, **41 recorded, 5 merged** into an existing
  punch of the same person and moment, **660 unmatched**, 0 refused, 0 server errors. Unmatched =
  device numbers that fit none of AMCO100..AMCO200 (the site's own OWN... and digit numbers); they stay
  on the site PC and are resent when a matching employee is added (by design).

## Steps [V]

| Step | Evidence | Result |
|---|---|---|
| Plan intent for Testing start | First `up` [51046602129](https://github.com/munaxa/munaxa-platform/actions/runs/51046602129) refused: plan carried unapplied changes from merged #527/#530/#532. Declared in [platform#559](https://github.com/munaxa/munaxa-platform/pull/559) (4183b3e) | Apply [51051251737](https://github.com/munaxa/munaxa-platform/actions/runs/51051251737), owner approved: 0 add, 2 change, 5 replace |
| H-20 arm | `h20-session-cleanup-gate-and-arm.py` MODE arm | P `munaxa-nonprod-session-cleanup-p-20261222t1700`, S `...-s-20261222t1730`, 8/8 gate checks |
| Testing up | [51051899437](https://github.com/munaxa/munaxa-platform/actions/runs/51051899437) | Success |
| Migrations by hand | identity-migrate:32, work-migrate:40, docs-migrate:11, control-migrate:11, school-migrate:12 | All exit 0; 11/11 healthy |
| Bulk loader | [munaxa-work#191](https://github.com/munaxa/munaxa-work/pull/191) (e0177bd): `tooling/testing-data/load-connector-test.mjs`; POST /employments now takes the roster's own employee number | Deployed [51055355116](https://github.com/munaxa/munaxa-platform/actions/runs/51055355116); loader run exit 0, 101 checked, 101 active with exact number, 0 problems |
| Loader sign-in | Owner OK on card 12:35 UTC: restore loader secret + Identity `mfa-reset` of the loader account | Done; loader secret scheduled for deletion again (30 days) |
| Connector "Cannot reach Munaxa" | Site PC Kaspersky scans HTTPS and swaps the certificate; the connector refuses a non-Munaxa certificate by design | Owner added an exclusion for sync.munaxa.com; hello 200 at 12:53 UTC |
| "Munaxa answered with a problem" | /numbers and /punches 500: Postgres "inconsistent types deduced for parameter $3" in `noteUnmatched` (first unmatched number ever) | Fixed by casts in [munaxa-work#192](https://github.com/munaxa/munaxa-work/pull/192) (e57ac54). Checked by applying all 73 Work migrations to local Postgres 16 and preparing all 21 fingerprint SQL statements: 21/21 OK with the fix, #17 fails without. Deployed [51073458737](https://github.com/munaxa/munaxa-platform/actions/runs/51073458737) |
| Person records showed "New, not yet active" | Loader activated the job but not the person record | [munaxa-work#193](https://github.com/munaxa/munaxa-work/pull/193) (6b9e5c4): loader sets person status active (same call as the admin "Activate"). Loader tests 63/63. Deployed [51082901410](https://github.com/munaxa/munaxa-platform/actions/runs/51082901410), loader re-run exit 0: 101 person records activated, 101 checked, 0 problems; loader secret scheduled for deletion again |

## Notes for the owner [O]

- Sites with antivirus HTTPS scanning (Kaspersky, ESET, Avast, ...) need an exclusion for
  sync.munaxa.com. An option to trust the Windows certificate store was mentioned but **not built**
  (new feature, needs owner yes).
- Testing stops by itself at 20:00 Amman. A later stop or extension is an addendum in this folder.
