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

### 3 Dec 2026, the start (UTC)

- 04:37 H-20 gate passed (every check true) and armed: P `munaxa-nonprod-session-cleanup-p-20261203t1030`,
  S `…-s-20261203t1100`; hard stop H = 10:30 UTC (13:30 Amman) **[V]**.
- 04:37 Up run [47036597774](https://github.com/munaxa/munaxa-platform/actions/runs/47036597774): gate,
  plan of the switches, database start, apply, all success **[V]**. New ALB
  `munaxa-nonprod-1730911685.eu-central-1.elb.amazonaws.com`.
- Migrations, each a `RunTask` on the latest revision (image digests checked against the pins), each exit 0,
  read from the task logs **[V]**:
  - `identity-migrate:14` (task 447fea15): applied `20261204090000_identity_employee_numbers`.
  - `work-migrate:7` (task 952f8ca4): applied the 7 Work migrations listed in section 1.
  - `school-migrate:6` (task 7ab73f99): applied the 4 School migrations listed in section 1.
- Work roles: `identity-bootstrap` cannot start (its execution role is denied the operator secret by the
  secret's policy, by design), so the seed ran as before on `work-demo-account:11` (Identity image
  `ca6c973`, migration-owner database URL) with a command override that unsets the account variables:
  `seed-work-roles.mjs --organisation munaxa-group --testing-personas --environment testing`
  (task 482febe6, exit 0): 7 production roles plus `work-company-doctor` and the 8 Testing personas
  written **[V]**. The loader secret was restored for that run only and scheduled for deletion again
  (10 Dec 04:52 UTC); its value was never read. Identity restarted (forced deployment) so it reloads the
  role definitions; new task healthy **[V]**.
- All 10 services running; all 9 target groups healthy **[V]**. Demo data: no data step ran; the
  migrations only add tables and columns **[E]**; the owner confirms on sign-in **[O]**.
- ~05:00 DNS step sent to the owner: the 6 Cloudflare CNAMEs (`id.test`, `docs.test`, `work.test`,
  `school.test`, `control-api.test`, `operator-test`) to the new ALB, at 09:00 Amman **[O]**.
- Work app for the phone: Testing APK
  [work-mobile-testing-1.0.9](https://github.com/munaxa/munaxa-work/releases/tag/work-mobile-testing-1.0.9)
  (built from `622d81f`).

Testing stops by itself at P (10:30 UTC) and S (11:00 UTC) unless the owner asks for more time.

### 3 Dec 2026, the stop and the afternoon restart (UTC)

- The owner's DNS change came at 10:46, after the hard stop: P ran the cleanup at 10:30 (execution
  SUCCEEDED; ALB deleted, services at 0, database stopped) and S at 11:00 **[V]**. No data was lost.
- 11:02 H-20 gate passed again and armed P `…-p-20261203t1630` and S `…-s-20261203t1700`
  (hard stop 16:30 UTC, 19:30 Amman) **[V]**.
- 11:03 Up run [47092071396](https://github.com/munaxa/munaxa-platform/actions/runs/47092071396)
  success; new ALB `munaxa-nonprod-1129311300.eu-central-1.elb.amazonaws.com`; all 10 services running
  on the same task definitions as the morning; all 9 target groups healthy **[V]**. No migration or role
  seed needed (done in the morning, same database).
- ~11:14 new DNS value sent to the owner for the same 6 CNAMEs **[O]**.

Lesson: each start makes a new ALB address, so the DNS change must come after the start and before the
hard stop; a later DNS change needs a new start.

### 3 Dec 2026, employee login, "merge everything" and the paused update (UTC)

**Employee login (owner chose "Set it up now").** Work's Employee login and Roles and access screens
answered "Role administration is not set up for this deployment" because Testing ran Identity with
`IDENTITY_ORGANISATION_API=disabled` (no Work product credential).

- platform#325 (merged): owner script `scripts/aws/owner/work-product-credential.sh` (`add|status`), same
  custody harness as `identity-sso-secrets.sh`; 4 tests.
- 12:00 the owner ran it in CloudShell **[O]**: `munaxa-nonprod/identity` ee802a9a (6619f4e2 plus
  `IDENTITY_PRODUCT_CREDENTIAL_WORK`) and `munaxa-nonprod/work-api` a027bba0 (54859853 plus
  `IDENTITY_PRODUCT_CREDENTIAL`); both AWSCURRENT, old pins AWSPREVIOUS (`ListSecretVersionIds`,
  metadata only) **[V]**. No value entered this session.
- platform#326 (merged) pinned both and set `identity_organisation_api = "enabled"`.

**Order mistake and recovery.** #326 was merged while Testing was still up, and `aws-session down` refuses
a plan with non-session changes (run 47105081941: the only extra changes were the 3 expected task
definitions). Recovery: 12:25 the independent cleanup state machine was started by hand with P's input
(`manual-stop-20261203t1226-employee-login`, SUCCEEDED: ALB deleted, 10 services to 0) **[V]**; #327
reverted #326; `down` run 47107780792 success; #328 re-landed #326 unchanged. P/S 16:30/17:00 disarmed
and 18:00/18:30 armed. Lesson: merge a stack pin PR only after `down`.

**Owner 13:09: "merge all PRs and make sure all fixes and features will be in Testing, also the map
view".** Merged by their threads or here: work#106 (search, names instead of IDs, searchable manager,
employee photo and list), #107, #108 (New employee in three steps), #109 + identity#68 + school#59
(salary viewer role, after security review platform#332), and the map fix below.

**Blank map (Work sites and School bus map).** Root cause: MapLibre adds `.maplibregl-map
{position: relative}` to the map element and its stylesheet loads after the app's, so the element's
Tailwind `absolute inset-0` lost and it was 0 px tall. The map data loaded (CloudFront: 27 requests,
0 % errors, 11:43-11:58) but drew into an empty box. Evidence: the deployed admin image's CSS has
`.absolute` in the layout sheet and `.maplibregl-map{…position:relative…}` in the page sheet; reproduced
in headless Chromium with the real map files from the bucket, the app's CSP and MapLibre 6.19.0: blank
with `absolute inset-0`, map drawn with `h-full w-full` **[V]**. Fixed in work#110 (a680fbf) and
school#60 (8850a24).

**Prepared update, not applied.** platform#333 (merged 68f8ed1) pins Work 2f5d5c8, Identity d5e2c0a,
School 14c8125 (digests read from ECR by tag), with the pending Employee login change: 14 task definitions
replaced. Apply run 47134919354 was dispatched; at 16:40 the owner said "We will not run test now", so the
run was cancelled before approval and P/S 18:00/18:30 were disarmed. Testing is DOWN: 0 ECS services, no
ALB **[V]**.

Next start (when the owner says): apply nonprod (owner Approve), H-20 arm, up; migrations (Identity,
Work `20261203120000_person_photo`, School `20261203140000_salary_viewer_role`); re-run seed-work-roles
(work-salary-viewer); School SalaryViewer for admin.tamer by the idempotent SQL from the salary role
thread, run through the School migrate task; send the owner the new DNS value for the 6 CNAMEs; check
Employee login, the new Work screens and both maps.
