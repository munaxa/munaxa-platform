# Jordan statutory profile store in Work payroll (30 Nov 2026)

Follow-up to [2026-11-29-jordan-payroll-engine](../2026-11-29-jordan-payroll-engine/). Owner chose
"Yes, build the store and API" on 30 Nov. Repo only: nothing deployed, AWS, Testing, DNS and
secrets untouched.

## Result

**[V]** munaxa-work#74 merged `2d1c5a5`, with all five CI checks green.

| What | Detail |
| --- | --- |
| Table | `payroll_statutory_profile` (migration `20261130150000_payroll_statutory_profile`). Append-only versions, RLS through `app_protect_table`, and a trigger that refuses every update and delete. The unique index on (tenant, employment, country, version) makes concurrent saves give one new version and one 409. |
| Read | `GET /api/v1/payroll/employments/{employmentId}/statutory-profiles/{countryCode}` needs `payroll.read-result` (two-step verification). Returns 404 when nothing is recorded, which means the default profile applies. |
| Write | `PUT` on the same path needs `payroll.manage`. Body is `{profile, expectedVersion?}`. Returns 400 naming each refused field, 409 for a stale version. Every save is a new version that records who saved it and when. |
| Validation | The Jordan pack's own parser `parseJordanProfile`. Amounts are strings of fils, unknown keys are refused, and the same parser reads the profile back when payroll is calculated. Only `JO` is accepted. |
| Runs | Each run captures the current versions into its immutable snapshot (`statutory_facts`) and into the snapshot digest, so a finalized payslip keeps explaining itself after the profile changes. The pack reads the `JO` entry. With nothing recorded it uses the default profile. If a stored profile no longer parses, it blocks the employee (`jo_statutory_profile_unreadable`) rather than quietly dropping the exemptions somebody recorded. |

Tests: payroll application tests, country-pack parser and pack tests, and a Postgres API spec (versions,
409, 400, tenant isolation, immutability).

## Still open

- **[O]** The admin form, `/employment/{id}/payroll-profile`, is built by the admin screens thread and opens as its own PR.
- Unchanged from the 29 Nov report: the 2027 SSC ceiling rule is needed before January 2027 payroll; the unverified SSC categories still block; Jordanian professional sign-off is needed before real payroll.
