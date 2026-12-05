# Work test manager and employee in Testing (5 Dec 2026)

Owner ask (4 Dec): two Work people with mobile app logins (an employee and her manager), password
`axa123`, a geofence for clock-in, many clock-ins and clock-outs, leave with an attachment for the
manager to approve, other approval requests, payslips for several months, realistic data in every
section. Owner "Start testing" 5 Dec 15:31 UTC. Owner chose on a card (16:48 UTC): create a
Testing-only approver account so past attendance and payroll get approved.

All data was made through Work's and Identity's own APIs and app routes (no database writes),
by `munaxa-work` `tooling/testing-data/load-mobile-test.mjs` (branch `claude/project-thread-1kagwv`).
No new feature, no product code change.

## Logins [V]

Organisation `munaxa-group` (Munaxa Group, the Testing demo company). Sign in with the employee
number, the organisation and the password.

| Person | Role | Employee number | Password |
| --- | --- | --- | --- |
| Yazan Qudah (person demo-p-101) | Operations supervisor, Work role `work-manager`, reports to Tariq (demo-p-014) | `EMP-2021-000004` | `axa123axa123` |
| Reem Haddadin (person demo-p-102) | Operations coordinator, reports to Yazan | `EMP-2023-000004` | `axa123axa123` |

`axa123` is refused: Identity's password minimum is 12 characters and Identity refuses to start
with a lower minimum, so the password is `axa123axa123` (Testing only). [V]

## What each person has [V] (loader `check` section, 17:06 UTC)

- **Geofence:** site "Amman office (test site)", centre 31.9625, 35.9095 (central Amman; the owner
  gave no location), radius 200 m. Both people are held to it; the app reports
  `locationRequired: true`. Clock-in and clock-out outside the circle or without location are
  refused by the server (ADR-0084).
- **Attendance history:** 25 Oct to 4 Dec, working days only, no punches on leave days. 109 past
  clock times, each requested by the person themselves ("previous attendance system") and approved
  by the approver account. Reem is late about one day in eight, absent 26 Nov, overtime to 18:30 on
  12 Nov and 1 Dec, forgot to clock out on 2 Dec: her own correction for that is **waiting**.
- **Leave (Reem):** annual 9-10 Nov approved by Yazan; sick 18 Nov with a medical report PDF
  (waiting); annual 14 Dec rejected by Yazan with a reason; annual 21-23 Dec with a flight booking
  PDF (waiting); annual 28 Dec (waiting). Yazan sees 3 requests waiting for him.
- **Leave (Yazan):** annual 23 Nov, waiting for his own manager Tariq (HR cannot decide the line
  manager step: `leave.rejection.not_your_approval_step`).
- **Claims (Reem):** overtime 12 Nov and fuel 5 Nov (20.000 JOD, receipt) approved by Yazan then HR;
  hospitality 19 Nov (48.750) rejected; overtime 1 Dec and business travel 25 Nov (35.500, receipt)
  **waiting for Yazan**.
- **Payroll:** September, October and November 2026 calculated, approved and finalised for both:
  **3 payslips each**.
- **Letters:** HR offers no letter type to employees in the demo company, so none was requested.

## The Testing-only approver account [V]

`payroll.approver.loader@example.test` (sub `02136f75-80bd-403e-91c8-eb592b7eb582`), roles
`work-testing-payroll-approver` and `work-testing-manager`, admitted to the demo Work tenant, password
from the loader secret (never printed). Work refuses self-approval of payroll and of attendance
corrections, so a second actor was needed (owner decision 16:48 UTC). Remove it when no longer needed.

## Problems met and fixed in the loader [V]

1. The roles list is `{ roles: [...] }`; the password probe treated a refused sign-in as "set".
2. Identity spends one fresh confirmation per HR setup code: the loader signs in again before each.
3. An earlier run made a second site with the same name; the duplicate is switched off.
4. Several failed sign-ins on the new employee login (before its password was set) hit Identity's
   home lockout, which is reported as a wrong password; waited 15 minutes.
5. The team leave view wraps the request (`{ request, approvalChain }`); the version is read inside.
6. The correction view has no proposed kind; matched by proposed instant, decided at the read version.
7. The approver account had to be admitted to the Work tenant (`POST /api/v1/identity/members`).
8. The loader turns on two-step for itself each run and keeps the key only in memory, so each run
   needed an Identity `operator-cli mfa-reset` first (references `work-test-people-load-5dec-*`).

## Testing operations [V]

- Testing started 5 Dec: Testing deploy run 47536770550 and aws-session up run 47537537196
  succeeded; automatic stop armed for 20:25 UTC (23:25 Amman).
- The `migrate` job of `aws-session.yml` was **skipped** on this dispatch (its `live` dependency is
  skipped, so the implicit `success()` fails). Migrations were run by hand: identity-migrate:15,
  control:8, docs:7, work:9, school:7, all exit 0. [R] fix the job condition (`if: always() && ...`).
- Work roles re-seeded (seed-work-roles, exit 0) for the salary viewer change, then Identity restarted.
- Loader secret restored for the run, then put back into scheduled deletion (4 Jan 2027).
  Temporary S3 object deleted.
