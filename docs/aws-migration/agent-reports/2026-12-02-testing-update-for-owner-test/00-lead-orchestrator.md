# Testing updated for the owner's test of 3 Dec 2026, 09:00 Amman

**Thread:** "Update Testing for 9 AM owner test". **Owner ask (2 Dec 2026 20:13 UTC):** "Update everything
now, tomorrow we will test at 9. So, at 9 I only will update DNS then connect. By the way, in the user
profile did you check that the user can turn off the MFA?" This is the owner's go to start Testing for
that session.

Labels: **[V]** verified, **[E]** estimated, **[U]** unverified, **[O]** owner action.

## 1. What goes into Testing

Every product at its `main` head. Images come from each repository's `publish-images-testing.yml` run
after green CI; digests were read from those run logs **[V]**.

| Product | Commit | Publish run | What is new since the last Testing pin |
| --- | --- | --- | --- |
| Identity api, migrate | `ca6c973` | 46952310338 | identity#62-#67: app account and signed-in devices, employee numbers and setup codes, HR gives logins (admins emailed), leave steps and company doctor role, claims role text |
| Work api, admin, migrate | `622d81f` | 46956027920 | work#96-#105: app HR features, employee number sign-in, payroll in the app, admin restyle (dark maroon menu), HR logins, clock-in geofence, leave steps, leave documents and hourly leave, overtime and reimbursement claims |
| School api, admin (-nonprod), migrate | `8254cd5` | 46940199859 | school#53-#58: staff without email, homework hand-ins, class pages and lesson plans, new look, absence alert |
| Control | `0aec28d` | (unchanged) | already at main |
| Docs | `dcb4c91` | (unchanged) | already at main |

Change: `infra/aws/stack/envs/nonprod.tfvars` image pins, the Stage E task expectation
(`nonprod.stage-e-tasks.json`, `scripts/aws/connector/e1-task-guard.py`) and
`nonprod.expected-changes.json` = **13 task definitions replaced, no create, no destroy**. No setting,
secret, IAM, service or ALB change. Connector script tests: 164 passed **[V]**.

New database migrations (run by the migrate tasks after the start):

- Identity: `20261204090000_identity_employee_numbers`
- Work: `20261202120000_compensation_one_decision_per_approver`, `20261202140000_attendance_work_sites`,
  `20261202160000_leave_approval_steps`, `20261202161000_leave_release_rejected_days`,
  `20261202162000_leave_default_approval_route`, `20261202170000_leave_request_attachment`,
  `20261202190000_leave_claims`
- School: `20261202120000_homework_hand_ins`, `20261202120000_staff_without_email`,
  `20261202130000_lesson_plans`, `20261202150000_student_absence_alert`

After the migrations, the Work roles are seeded again (`seed-work-roles`) so the new permissions
(`people.read-own`, `identity.employee-login.manage`, HR payroll read, doctor role) reach the roles.

## 2. Can a customer turn off two-step themselves?

**Yes [V, code].** munaxa-identity ADR-0014 (owner decision 1 Dec 2026): a person turns two-step on
and off on the web "Two-step sign-in" page (`/api/auth/mfa/recovery-codes`, linked from the Work
account menu) and in the Work app (Two-step screen, "Turn off"). The one exception is a factor that
`MFA_POLICY` requires: Identity refuses to turn it off (`required-by-policy`,
`MfaFlowService.requiredAnywhere`, which looks at every organisation the person belongs to). In
Testing only `control-operator-admin` and `control-operator-viewer` are required
(`identity_security_config.mfa_privileged_roles`).

So a customer user (Work, School, Docs roles only) can turn it off. The owner's own test account holds
`control-operator-admin`, so on that account "Turn off" is refused by design; to see the turn-off
work, use a customer account (for example a demo employee login).

## 3. Steps and evidence

Filled in as they happen (times UTC).

- 20:26 The AWS connector was signed in again by the owner. ECR `DescribeImages` by tag confirms all 8
  new digests equal the pins (`testing-ca6c973`, `testing-622d81f`, `testing-8254cd5`,
  `testing-8254cd5-nonprod` for School admin) **[V]**. Testing down: 0 ECS services, database
  `stopped` **[V]**.
- 20:31 platform#322 merged (`133eab7`) after green CI.
- 20:31 Apply run [46964263481](https://github.com/munaxa/munaxa-platform/actions/runs/46964263481),
  approved by the owner: plan **0 to add, 0 to change, 13 to replace, 0 to destroy**, matching
  `nonprod.expected-changes.json`; 20:48 "Applied the saved plan of commit 133eab7" **[V]**. Testing
  stays down until the morning start.
