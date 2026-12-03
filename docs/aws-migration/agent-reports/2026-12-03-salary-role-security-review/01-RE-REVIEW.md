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

## Second re-review (M-2, N-1, N-2)

Heads: identity#68 `83a2c78` (db78124, 83a2c78), work#109 `96cda43` (96cda43), school#59 `68a6b9f` (68a6b9f).

| Finding | Status |
| --- | --- |
| M-2 HR setup code then sign in as the employee | **Fixed [V]** (owner chose refuse). `organisation-setup-code.service.ts` refuses `account-in-use` (409) when the caller is not an administrator and the employee set a password more than 60 s after the login was made, the same rule `unusedInvitation` uses. HR can still give a code to a new or never-used login; administrators can still reset. Integration test added, ADR-0016 rule 5 updated. Residual (Low): the rule reads `passwordUpdatedAt` only, so an account that signs in without ever setting its own password would not count as in use; setup-code accounts always set one on redemption, so this does not apply to the employee-number path today. |
| N-1 Letters screen empty list | **Fixed [V].** `forIssued` treats `detail.valuesWithheld === true` as withheld, so the notice shows. |
| N-2 school admin gives themselves Salary viewer | **Partly fixed [V].** `setRoles` now refuses a self-grant of `SalaryViewer` not already held (e2e added). But `POST /v1/users/app-access/employees/:employeeId` (`grantEmployee`, also `user:manage`) calls `ensureAccount`, which finds an existing account by email and assigns every requested role (`app-access.repository.ts:183-186`). An administrator who sends their own email with the `SalaryViewer` role id gets the role. Still Low: only the school administrator holds `user:manage`. **[R]** Apply the same self-grant refusal in `ensureAccount` (or in `RbacService.assignRole` when the actor is the target). |

**Result: 0 Critical, 0 High, 0 Medium. Lows open: N-2 (second route), M-2 residual (informational).**

**N-2 follow-up (school#59 `4a00d0b`): fixed [V].** `grantEmployee` now refuses (403) any app-access grant that includes `SalaryViewer`, checked after role ids resolve to keys and before both the existing-account (`ensureAccount`) and no-email paths; parent and student grants use fixed roles. The role can now be given only from Users and roles, where self-grant is refused. e2e added. **Final: 0 Critical, 0 High, 0 Medium, 0 Low open; M-2 residual informational.**
