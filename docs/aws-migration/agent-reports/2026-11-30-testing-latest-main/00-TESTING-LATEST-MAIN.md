# Testing brought up with the latest main of every product (30 Nov 2026)

Owner request: Tamer, 30 Nov 2026 08:56 UTC, "Go": bring the nonprod Testing environment back up with
all the latest merged code, so he can test Docs, Work and School as a customer would.

## In plain words

Every product in Testing now runs the code that is on `main` today. Nothing new was switched on:
features that still need a setting or a secret (listed at the end) stay off until Tamer says yes.

## 1. The re-pin (this PR)

Images were already published automatically by each repository's `publish-images-testing.yml`
after its last merge. Each digest below was checked in ECR on 30 Nov 09:02 UTC with the root
connector (tag `testing-<sha>` present). All were published under the Testing-only OpenSSL
exception D-SSL-2026-11 and are listed in `infra/aws/stack/dssl-exception.tf`.

| Product | main head | Images | Publish run |
| --- | --- | --- | --- |
| Identity | `e86abe9` | api `769cc600…`, migrate `3065c906…` | 46373816202 |
| Control | `b4733e7` | api `fd6fa601…`, migrate `de9130f1…`, portal `89fbe7ff…` | 46312804046 |
| Docs | `0fdb7af` | api `5774e55e…`, web `f76af7eb…`, migrate `be45ad72…` (antivirus unchanged) | 45898656681 |
| Work | `b7764d1` | api `870b9c11…`, admin `a434bb70…`, migrate `aa317504…` | 46377228617 |
| School | `d581fd2` | api `49d06d95…`, admin `-nonprod` `97802a3b…`, migrate `f5ba2308…` | 46374255220 |

Files: `envs/nonprod.tfvars` (images), `dssl-exception.tf` (14 digests added),
`envs/nonprod.stage-e-tasks.json` and `scripts/aws/connector/e1-task-guard.py` (manifest images),
`envs/nonprod.expected-changes.json` (declaration).

The declaration keeps the 10 task definitions of the test-school switch (platform#237, merged but
not yet applied) and adds 10 more for the new images: **20 task definitions replaced, nothing
else** (no create, destroy, IAM, secret, ECS service or ALB change).

Startup check: no new image needs a setting Testing lacks. Identity's new organisation role API is
already `disabled` in Testing, native app sign-in defaults to off, and the grant transport is stated
(`embed`/`accept`, platform#234). Docs keeps password sign-in, because no Identity client for Docs
is configured (`docs.tf` `docs_password_sign_in`).

**Deadline:** the D-SSL exception expires 2026-12-01T00:00:00Z (03:00 on 1 Dec in Amman). From then
the guard refuses a Testing `up` with these images, so this session ends before then.

## 2. Session log

All times UTC, 30 Nov 2026. AWS steps ran through the root connector; every check returns names,
digests, statuses and exit codes only, never a secret value.

| Time | Step | Result |
| --- | --- | --- |
| 09:21 | platform#247 merged `a709d20`; apply dispatched (run 46389661181) | [V] |
| 09:22-09:24 | Owner approved plan and apply (two clicks) | Plan matched the declaration exactly: 0 add, 0 change, 20 replace, 0 destroy. Apply succeeded. [V] |
| 09:25 | H-20 gate and arm (connector) | All 8 gate checks true; P `...-p-20261130t1520`, S `...-s-20261130t1550` armed. [V] |
| 09:25-09:34 | `aws-session.yml` up (run 46390352982, hard stop 15:20) | Success. ALB active, 10 services running, 9 target groups healthy. [V] |
| 09:35 | Migrations: identity-migrate rev 8, control-migrate rev 4, docs-migrate rev 4, work-migrate rev 2, school-migrate rev 2 (image digests checked before each RunTask) | All exit 0. [V] |
| 09:37-09:40 | C-8G read window opened (20 min), identity-bootstrap rev 10 `test-school-organisation`, window closed | Exit 0; stack back to `closed`, expiry 2000-01-01. [V] |
| 09:40 | One-run secret `munaxa-nonprod/school-provision/munaxa-demo` created, school-provision rev 3 run, secret deleted | Exit 0. Admin's old Munaxa account forgotten. Invitation "unavailable": Identity's public host still pointed at the old load balancer. |
| 09:53 | Owner updated the 6 Cloudflare CNAMEs (id.test, docs.test, work.test, school.test, control-api.test, operator-test) | [O] |
| 09:54 | One-run secret recreated, school-provision run again, secret deleted | Exit 0; "Munaxa invitation for the administrator: invited". [V] |
| 09:57 | Owner issued licence credentials in Control for docs-nonprod, work-nonprod, school-nonprod | New AWSCURRENT versions in all three `-control-token` secrets (09:57:12 to 09:57:42), the 29 Nov placeholders now AWSPREVIOUS. [V] |
| 09:58-10:06 | Force new deployment of docs-api, work-api, school-api (the token is read unpinned at start) | All three rollouts COMPLETED, target groups healthy. [V] |
| 10:00-11:04 | Control licence checks | Docs entitlement calls return 200 every minute since the restart (54 of 54 in the last 40 minutes, no 401). Work and School check their licence on use, so no call was seen before Tamer opened them. [V] |
| 10:02 | Owner: "No email arrived" | Resend showed the 09:54 invitation **Bounced**: the mailbox did not exist yet. Tamer had created it after the first attempt. [O] |
| 10:05-10:16 | School-provision re-run twice (one-run secret created and deleted each time) | Exit 0, "reinvited"; Resend marked the next send **Suppressed** because of the earlier bounce. Tamer removed the address from the Resend suppression list. [V][O] |
| 10:17 | Final re-send | Delivered (Tamer opened it later, see 10:59). [O] |
| 11:00 | Owner screenshot after the password page said done | **Bug B-1** (below): the "sign in" link lands on `https://id.test.munaxa.com/`, which answers 404 "Cannot GET /". Workaround given: sign in from school.test.munaxa.com with school code `munaxa-demo` and "Sign in with Munaxa". [O] |
| 10:59-11:00 | Identity log: invitation link POST `/password/reset` 400 (B-4: address in use in Munaxa Group); "Forgot password" then reset the owner's **Munaxa Group** account (11:00:17), not the school one | The school account still had no password; this explains the later refusals. [V] |
| 11:08-11:22 | Sign-in attempts from School: wrong organisation (B-2, B-3), then `munaxa-test-school` refused (no password, see B-4) | [V] |
| 11:21 | identity#47 (B-3 fix) merged `2fb1bf4` on owner's card choice | Not in Testing until the next Identity image. [V] |
| 11:27 | One-run secret created, school-provision run (task df7d3cc6), secret deleted | Exit 0, "reinvited". Owner asked to use only the newest email. [V] |
| 11:31 | Owner changed `munaxa-nonprod/identity-operator` in the console as root (CloudTrail) | Value never read here. [V] |

### Bugs found

- **B-1 (Identity, low):** after an invited user sets a password, the page sends them to the bare
  Identity host. Identity has no page at `/`, so the user sees "Cannot GET /". Expected: back to the
  product that sent the invitation (here School), or a plain "Password set, return to your app" page.
  No data or security effect; it stops a new customer at the last step. Fix belongs in munaxa-identity
  (invitation completion redirect, or a root page). Not fixed in this session.
- **B-2 (Identity, medium for usability):** at 11:03 Tamer's "Sign in with Munaxa" on School failed
  with "Munaxa sign-in did not complete". Identity logged `oidc.authorize.organisation_mismatch` for
  client `school-munaxa-demo` and returned `access_denied`: the browser still held his Identity session
  from signing in to Control (Munaxa Group organisation). The check itself is correct (no cross-
  organisation sign-in), but the person gets no way out. Expected: Identity offers "You are signed in
  to another organisation, sign out and continue". Workaround: a private window. Not fixed here.
- **B-3 (Identity, medium):** in a private window at 11:08, School sent Tamer to sign in with the
  school's organisation hidden. One wrong password, and the retry page dropped the organisation and
  showed an empty box; he typed `munaxa-group` (his other organisation), signed in, and School refused
  it again (11:09:39 `organisation_mismatch`). Fixed in repo: identity#47 keeps a product-named
  organisation hidden on the retry page. Reaches Testing with the next Identity image. Workaround
  today: type `munaxa-test-school` if the box appears.

- **B-4 (Identity, root cause of the School sign-in failures):** the invitation for the School admin
  can never be accepted, because its address already signs in to Munaxa Group (the operator account).
  Identity refuses an invitation's first use when the address is in use in another organisation
  (`#claimedElsewhere`, Work security review 02 S2-1), which is intended. But the person only sees
  "This reset link is invalid, already used or expired" (10:59:32 and 11:29:24/11:30:11, POST
  `/password/reset` 400), and asking for a new link cannot help. Expected: a plain message that the
  address already belongs to another organisation. Resolution for Testing: a separate address for the
  School admin (owner to choose). Message not fixed here.

### Lessons for the next session

- Update the Cloudflare records **before** provisioning, otherwise the invitation is "unavailable".
- Create the admin mailbox before the first invitation. A bounce puts the address on Resend's
  suppression list, and every later send is dropped until it is removed there.
- Identity allows one invitation per address per organisation every 10 minutes.

## 3. Still off (each needs Tamer's yes)

- Work: Identity organisation role API and the Work product credential for it; Work SES email and S3
  file storage.
- School: the `school-nonprod` wildcard client and `SCHOOL_ONBOARDING` (one-step "New school" from
  Control).
- Work self-service portal images (`/me`, `/team`) are merged but not in Testing.

### Operator secret now out of date

At 11:00:17 the owner reset the password of his Munaxa Group Identity account through "Forgot
password". `munaxa-nonprod/identity-operator` (last changed 09:39 UTC, value never read) still holds
the bootstrap-time password, so `IDENTITY_OWNER_PASSWORD` no longer matches Identity. Nothing signs in
with it automatically; only the identity-bootstrap task reads it, and only when run. Refresh it, or
leave it, by owner choice.

## 4. Session end

Testing went **down early**, at about 13:05 UTC (run 46423436499, success), to roll in the
one-account-for-all-apps update (section 5). Owner instruction, 13:13 UTC: "After approval dont start
the test". After the apply, Testing stays down until Tamer asks. H-20 P and S (15:20 and 15:50 UTC)
fire on an already idle stack and delete themselves.

The D-SSL exception ends 1 Dec 00:00 UTC (03:00 Amman). The next start needs that exception renewed,
or the images rebuilt on a fixed OpenSSL, before `aws-session.yml` up.

## 5. Afternoon: Work, Control and one account for all apps

| Time | Step | Result |
| --- | --- | --- |
| 11:32-11:36 | Owner chose the Microsoft, Google and Slack model: one account per person, member of several organisations with a role in each, and an organisation switcher | Built in a separate thread: identity#48, control#22, work#79 (ADR-0010). [O] |
| 11:44-11:57 | Work sign-in refused (401): the owner's Munaxa Group account had no Work role and no Work membership. `role-assign` refuses privileged roles, so the C-8G window was opened, identity-bootstrap ran `bootstrap-account.mjs --organisation munaxa-group --role work-testing-org-admin`, and the window was closed. Then work-migrate ran `bootstrap-tenant.mjs --tenant-id <work demo tenant>` (dry run, then real) | Both exit 0; window back to `closed`. Owner signed in to Work. [V] |
| 12:03 | Work pages answered 402 `CONTROL_PLANE_NO_SUBSCRIPTION`: Control had no Work subscription for that tenant | Owner steps in Control: Customers, Link a product tenant, a Work plan (features `payroll compensation recruitment performance learning career relations assets`, limit `employees=unlimited`), Start subscription. [O] |
| 12:18 | Owner had typed wrong plan features | Plan versions are frozen: draft a new version, publish it, retire the old one, move the subscription with Change plan. Owner asked for a feature picker; built as control#23 in another thread. [O] |
| 12:33 | Owner card: "Yes, roll it in today" | Re-pin of Identity (b770a4e), Control (3fe205f, includes #22 and #23) and Work (346ca8b) prepared as platform#251. [O] |
| ~13:05 | `aws-session.yml` down (run 46423436499) | Success. [V] |
| 13:41 | platform#251 merged `33a2fa2` (one Lint/Test re-run: an unrelated timing test, `performance.test.ts`, missed its 0.1 s bound by 3 ms) | [V] |
| 13:42-14:02 | Apply dispatched on main (run 46431133774); owner approved plan and apply | Plan matched the declaration exactly: 0 add, 0 change, 12 replace, 0 destroy. Apply succeeded 14:02. [V] |
| 14:03 | Check after apply (connector) | Cluster `munaxa-nonprod`: 0 services, 0 running tasks. Testing stays down. [V] |

After the next start, before testing: run identity-migrate, control-migrate and work-migrate (new
Identity migration `20261202090000`), invite the owner as staff in `munaxa-test-school` (the join now
works for an address that is already in Munaxa Group), then sign in to Control, Docs, Work and School
with the one account.
