# Re-review: salary role fixes

**Date** 3 Dec 2026 · read-only, nothing deployed, Testing stays off

| Repo | PR | Head reviewed |
| --- | --- | --- |
| munaxa-work | #109 | `90f92d8` (fixes in `f71bfaa`, persona spec `a193986`, wiring `90f92d8`) |
| munaxa-identity | #68 | `3358d29` (formatting and token-size count only since `ecef0c0`) |
| munaxa-school | #59 (new) | `f1ab0ff` |

## Result

**0 Critical, 0 High, 0 Medium open in code. M-2 is with the owner. 2 new Lows.**

| Finding | Status |
| --- | --- |
| H-1 issued salary letters under `letter.read` | **Fixed [V].** `readIssuedLetterHandler` loads the template version and, when it exposes `salary` or `payroll` (or the version is missing: fails closed), returns `substitutedValues: {}` and `valuesWithheld: true` unless the caller holds `letter.include-salary`, which ADR-0088 drops without the salary role. Two tests: salary letter withheld after the grant is removed; a non-pay letter still shows its values. |
| H-2 School salaries with no role | **Fixed [V]** in school#59. New `hr:salary:read`, held only by the new `SalaryViewer` role. `permissionsForRole` removes it from `'*'`, and the boot-time RBAC sync builds role grants through that function, so `SchoolAdmin` does not get it. `setRolePermissions` drops it from every role except its own baseline, so it cannot be put into a custom role. Contract list, get, create, update and renew return `baseSalary`, `currency`, `allowances`, `benefits` as null without it, and refuse (403) any of those fields on write. The contracts tab hides the fields and does not send them. Only the contract controller returns pay (the HR dashboard reads contract end dates only, and contract writes record no audit metadata). Migration adds the system role to every school without giving it to anyone; `key` is text, so the new enum value is not used in the same transaction. e2e test covers a school admin without the role. |
| M-1 offer pay under `recruitment.application.read` | **Fixed [V].** `readApplicationHandler` returns offers only when the caller holds `recruitment.offer.read` (dropped without the salary role). Recruitment now receives the request permission checker (`PlatformPermissionChecker`, reading the post-rule request grants; system context holds nothing). Test added. |
| M-2 HR setup code then sign in as the employee | **Open, with the owner [O]** (builder recommends option (c)). |
| L-1 deployment two-step lists | **Accepted.** Control-only lists are the owner's 1 Dec decision; Work still requires two-step for pay grants, so it fails closed. |
| L-2 persona sync in work#109 | **Fixed:** stated in the PR body. |
| L-3 claim amounts | Informational, unchanged. |

## New Lows

- **N-1 (Work admin, display only).** The Letters screen decides "salary hidden" from a missing
  response (`apps/admin/src/letters/api.ts`, `valuesWithheld: detail === undefined`). It now gets a
  response with empty values and `valuesWithheld: true`, so it shows an empty list instead of the
  notice. No figure leaks; read `detail.valuesWithheld` in `forIssued`.
- **N-2 (School).** A school administrator (`user:manage`) can give the Salary viewer role to their
  own account; Identity refuses self-assignment for Work roles, School's `setRoles` has no such check.
  The owner's rule is met (the person then holds the role), but a self-grant is quiet. Refuse
  self-assignment of `SalaryViewer`, or audit role changes.

CI on work#109 and school#59 was still running at the time of this re-review; no tests were run here.
