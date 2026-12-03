# Salaries are seen only with the salary viewer role (Work, Identity, School)

Date: 3 Dec 2026. Owner request (Tamer): "salary in all application have a special role that no one
can view unles he have this role even the hr manager".

## Outcome

| Repository | PR | Merge commit | What |
| --- | --- | --- | --- |
| munaxa-work | #109 | `2f5d5c8` | Permission `compensation.salary.read`; without it a session loses every pay grant (ADR-0088) |
| munaxa-identity | #68 | `d5e2c0a` | Production role `work-salary-viewer` (privileged, two-step); HR setup codes only for unused logins (ADR-0017, ADR-0016 rule 5) |
| munaxa-school | #59 | `14c8125` | Permission `hr:salary:read` and role `SalaryViewer`; contracts hide and refuse pay without it |

Nothing deployed. Testing stays off (owner rule of 2 Dec).

## What the rule is [V]

- **Work.** `withSalaryRule` (`apps/api/src/identity/salary-permissions.ts`) runs on every session
  after the two-step check. Unless the session holds `compensation.salary.read`, it removes every
  compensation and payroll permission, `letter.include-salary` and `recruitment.offer.*`. This covers
  the pay screens, payroll runs, payslips, the person page's pay, the pay step of New employee
  (work#108), offers inside job applications, and the values of issued salary letters.
  The HR manager (`work-hr-admin`), payroll admin and payroll approver keep their pay permissions,
  but these work only with the salary viewer role as well.
- **Our reading, stated for the owner [R]:** an employee still sees their **own** payslip and own
  pay (`-own` permissions are not affected). Only other people's pay needs the role.
- **Identity.** `work-salary-viewer` ("Munaxa Work - salary viewer") is the only production role
  carrying the grant. It is privileged (two-step at sign-in) and, as before, nobody can give a role to
  themselves.
- **School.** `hr:salary:read` is held only through the new `SalaryViewer` role. It is excluded from
  SchoolAdmin's `*`, the role editor cannot add it to any other role, app access cannot give it,
  and nobody can give it to themselves. The contracts API returns pay fields as empty and refuses to
  write them without it. **Nobody gets SalaryViewer automatically** [O]: an administrator gives it to
  the people who should see pay.

## Security review

Independent review in munaxa-platform#332 (`2026-12-03-salary-role-security-review/`), with
re-reviews in file 01: 0 Critical, 2 High, 2 Medium, 3 Low at first; all High and Medium fixed.

- H-1 issued salary letter values, H-2 School contracts, M-1 offers inside applications: fixed.
- M-2: HR could give a setup code to a login already in use and sign in as the employee, which would
  show that person's payslip. **Owner decision 3 Dec: refuse.** Identity now answers 409
  `ACCOUNT_IN_USE`, and only an administrator may reset such a login.
- N-1 (Letters screen notice) and N-2 (self-grant of SalaryViewer in School, including through app
  access): fixed.
- Remaining Lows (L-1 tfvars two-step lists are Control-only by the 1 Dec owner decision; L-2 earlier
  leave persona drift carried in the fixture; L-3 informational): no change.

## Demo and Testing

admin.tamer holds all 8 Work testing personas in Munaxa Group; the payroll preparer and approver
personas carry the salary grant, so admin.tamer still sees salaries [V by persona spec].

## Deploy steps when Testing starts [O]

1. Deploy Identity, Work and School at the merge commits above. School runs the
   `20261203140000_salary_viewer_role` migration.
2. Re-seed Work roles in Identity (`seed-work-roles`), so `work-salary-viewer` exists.
3. Give `work-salary-viewer` (Work) and `SalaryViewer` (School) to the people who should see pay.
   Without it, HR managers see no pay. This is the intended behaviour.
