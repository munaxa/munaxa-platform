# One Testing company for every app ("Munaxa Test")

Date: 1 Dec 2026. Thread "Set up one Munaxa Test company for all apps".
Owner request (Tamer, 1 Dec 09:01 UTC): "Also for control and license, make the test unified for all
applications like company munaxa test, i dont want to change code for each application while testing."

Labels: **[V]** verified, **[E]** estimated, **[O]** owner action required.

## Reading of the request

Before this work, Testing had three different "companies" depending on the app:

| Where | Docs | Work | School |
| --- | --- | --- | --- |
| Control customer | "Munaxa internal" | "Munaxa internal" ("work test" existed but was empty) | **none** (School tenant reported, never linked, so no licence) |
| Identity organisation (what sign-in picks) | munaxa-group | munaxa-group | **munaxa-test-school** |

So School needed a different organisation at sign-in (the organisation picker or a school code), and
School had no subscription in Control. **[V]** (read-only queries of the Control and School
databases from one-off tasks, 09:03-09:06 UTC.)

Target: one customer **"Munaxa Test"** in Control holding the Docs, Work and School tenants, each with
an active subscription, and all three apps on **one Identity organisation (munaxa-group)**, so one
sign-in reaches every app with nothing to switch or type.

## Part 1: Control (DONE 1 Dec ~09:25 UTC) [V]

Repeatable script `scripts/aws/testing/control-test-company.cjs` (this PR). It runs inside the
running control-api image as one ECS task (command override, no new image) and uses Control's own
services, so each change is audited like a portal click (actor `testing-setup:control-test-company`).
A second run changes nothing. Dry run by default; `APPLY=yes` writes; `CLOSE_EMPTY=yes` closes other
customers that hold nothing.

Dry run (task fd3cd94d), then apply (task f28b6958, exit 0):

```
rename customer "Munaxa internal" to "Munaxa Test" (it holds the Docs tenant)
Docs: tenant d75d9645-d2da-48c3-af91-ab6f36e789a8 already linked
Work: tenant 01a22667-9d61-7a50-9c60-f16f269f9e00 already linked
School: link tenant 4440eafe-3d24-47e3-98f9-f9b7040fc7dc as "Munaxa Test School"
Docs: subscription ACTIVE until 2027-11-25T13:20:42.062Z
Work: subscription ACTIVE until 2027-11-30T12:12:28.350Z
School: add ACTIVE subscription on plan "Full school test"
close empty customer "work test" (reopen in the portal if needed)
done
```

Left as it was: the pending School onboarding request "alsabila" (from the owner's "Sabila" try this
morning) stays on the customer; it does nothing while one-step school creation is off in Testing.

How to run again (any operator with the AWS connector): RunTask of the latest
`munaxa-nonprod-control-api` revision with the service's network configuration, container
`control-api`, command `["node", "-e", <file contents>]`, environment `APPLY=yes`. The file is under
the 8 KB override limit.

## Part 2: School on the same organisation (PREPARED in this PR, needs the owner's yes) [O]

`envs/nonprod.tfvars`: the Testing school's Identity client `school-munaxa-demo` and School's
`school_identity_sign_in` entry name organisation **munaxa-group** instead of munaxa-test-school.
Identity api and migrate are re-pinned at the same time to `02e8463` (publish run 46611666239,
listed in `dssl-exception.tf`): it carries identity#51 (signed-in page instead of "Cannot GET /"
after joining from an invitation) and identity#53 (sign-in in the product's look); no new
migration. No secret, IAM, service or ALB change; no DNS step.

Declared plan (`nonprod.expected-changes.json`): **7 task definitions replaced** -
`module.identity[0]`, `module.migrate["identity"]`, `identity_bootstrap[0]`, `identity_probe[0]`,
`work_demo_account[0]` (the four use the Identity image), `module.school_api[0]`,
`school_provision[0]`. The Work pin from the "Load Work demo data in Testing" thread joins this PR
so the owner approves one apply, and School api and admin are re-pinned at `7106ec9` (school#45:
sign in without a school code; run 46614859437). Final declaration: **11 task definitions**.

The apply runs only while Testing is down (the stack's own apply plans services off). The owner
asked at 09:13 UTC to stop the test and update everything at once; Testing went down at ~09:20 UTC
(run 46614453153, H-20 schedules removed). The
manifest (`nonprod.stage-e-tasks.json`), its copy in `e1-task-guard.py` and
`tests/stage-e-manifest.tftest.hcl` follow the same two values.

After the apply (owner clicks the aws-nonprod gate):

1. Identity and School API restart on the new settings. Everyone is signed out once (Identity's
   session cache restarts with it).
2. Run `school-provision` once with a fresh one-run secret `munaxa-nonprod/school-provision/munaxa-demo`
   (`ADMIN_EMAIL` = the owner's Testing address), then delete the secret. It forgets the school
   administrator's old munaxa-test-school account and invites into munaxa-group, which reports
   `exists` because the owner is already a member there. The next School sign-in connects the
   owner's munaxa-group account.
3. Check: sign in once at Docs, then open Work and School with no organisation choice.

Security notes:

- The school's client may invite staff (`identity_oidc_invite_clients`), now into munaxa-group, the
  organisation Munaxa Group's own operators belong to. An invitation creates a member with a checked
  address and **no role** (Identity `oidc-accounts.service.ts`); Docs creates no account on
  membership alone (docs#194), and Control admits only the subject allow-list with MFA. Testing
  only; production keeps one organisation per customer.
- munaxa-test-school stays in Identity, unused. Nothing is deleted.

## Coordination

- "Load Work demo data in Testing" thread: told the one company is munaxa-group; it loads the Work
  demo company there at the next Testing up. Its Work pin rides in this PR (commit "Testing: pin Work
  api and admin at a01a663"): work_api `sha256:d503fbb7...1042e` and work_admin
  `sha256:65d3d3b9...a32e1` (publish run 46614897876; work#87 demo loader answers Identity's two-step
  sign-in, review report 2026-12-01-work-demo-loader-mfa-review; work#86 sidebar redesign; work#85
  OpenSSL 3.5.9-r2). work_migrate stays at ba47826 (no migration). Adds 3 task definitions
  (work-api, work-admin, work-demo-loader) to the declaration; both digests listed in
  dssl-exception.tf. Connector tests 164 passed, test_dssl_exception.py 4 passed.
- "Bring Testing up for owner testing" thread owns the running Testing; the apply in Part 2 runs only
  after the owner's yes.
- Sign-in without a school code: munaxa-school#45 (other thread) removes the code step for everyone;
  this change makes the organisation the same for all three apps.
