# Testing moves to the latest Munaxa versions (2 Dec 2026)

Owner decision: Tamer said "Yes" at 05:57 UTC on 2 Dec 2026 to one combined Testing update (project
chat). The yes covers merging this change and the Testing apply; Tamer approves the apply run on
GitHub himself. Testing stays off until he asks for it.

Legend: [V] verified in this thread, [O] needs the owner, [I] inferred, not checked live.

## What Testing gets

| Area | What changes | Source |
| --- | --- | --- |
| OpenSSL | Every Alpine image is built with OpenSSL 3.5.10-r0 and passes the permanent scan gate with no exception. The Testing-only exception D-SSL-2026-11 is retired. | identity#59, control#28, docs#199, work#92, school#49; report 2026-12-01-openssl-exception-renewal file 02 |
| Two-step | Optional for customers in Work, School and Docs; Control operator staff still need it (`MFA_PRIVILEGED_ROLES` = Control operator roles only). Email-first company sign-in and password reset on the apps' own screens. | identity#61, work#93, school#52, docs#200, platform#291; report 2026-12-01-optional-two-step-and-app-sign-in |
| School apps | Munaxa Teacher and Munaxa Driver sign in on their own screen; School's server exchanges that sign-in once for a School session. New Identity native client `school-mobile` with `exchange_clients = ["school-munaxa-demo"]`. | identity#60, school#51, platform#286; report 2026-12-01-school-app-sign-in |
| Bus tracking | School with live bus trips from the driver's phone, office Live buses map, stop placement. `school_app_sign_in` returns for the browser fallback (Microsoft/Google, first-time two-step setup), with test app schemes (Testing only). | school#48, platform#280/#283; report 2026-12-01-bus-tracking |
| Work app | Native sign-in for `work-mobile` and the Testing APK key in assetlinks.json, merged before but never applied. | platform#281; report 2026-12-01-work-mobile-app |

## Image pins (publish-images-testing.yml, ECR eu-central-1) [V]

Every product at its main head on 2 Dec 2026 05:58 UTC. Digests read from each publish run's job log
(the `docker buildx` export and the pushed `repository@sha256` line); every run concluded `success`.

| Image | Commit | Digest | Run |
| --- | --- | --- | --- |
| munaxa-identity/api | c4a8d62 | `sha256:27a190afafa6b68913b30ce008ed108984e3c439bb293cac3ec29fd27714e973` | 46753489038 |
| munaxa-identity/migrate | c4a8d62 | `sha256:432b0e3303bd97b4112d6aa4f616de24601338c103f3c7fd9e6c910360c4731e` | 46753489038 |
| munaxa-control/api | 0a60dcf | `sha256:2cb7a52203286a74ccde1f1a34a1a16607c85bc648cdf28cb3d5baec1b9aea7d` | 46718999919 |
| munaxa-control/migrate | 0a60dcf | `sha256:6e798a28f9f71bce3f55e8f0b14b5104110f5ce94500d9b4e36574f4fae3d299` | 46718999919 |
| munaxa-control/portal | 0a60dcf | `sha256:fc4eb9175c5c67de31bfab8b0900f0e09444e30ddd03b2f698196ac51ff21a6a` | 46718999919 |
| munaxa-docs/api | dcb4c91 | `sha256:3663490119bda342fc588de2f0c162deb2b89427a05def40d2c9e2eac51a323a` | 46757399279 |
| munaxa-docs/web | dcb4c91 | `sha256:03834bbdc234c7f76e5fa3269090ba171ff2b8ff5767b6118c1955441b65813e` | 46757399279 |
| munaxa-docs/migrate | dcb4c91 | `sha256:3c5ab0c0f3460900e7a2dafe4f0e025d02dc3621e5d2d44215536d078a9b04e6` | 46757399279 |
| munaxa-docs/antivirus | dcb4c91 | `sha256:ccf6f8b371e105a0e58cceef3e244e24975b10a7166fd55ed312a32cea030d7e` | 46757399279 |
| munaxa-work/api | 00899c3 | `sha256:b6a80f7f0166cf2fdaa6008b2ebda69e0e1b9ba93d9165633a450ec228fe4d0a` | 46755721249 |
| munaxa-work/admin | 00899c3 | `sha256:f11c5859ec3dfe2a74c3fe0a9e044512601b3eb50c96a4b2444725de6a2efabd` | 46755721249 |
| munaxa-work/migrate | 00899c3 | `sha256:6dd1ad6de3889f14cba1004405aa674f323027712e3af9e9734fdca6337d1f7e` | 46755721249 |
| munaxa-school/api | ccba295 | `sha256:cfe3dafc0ad2954ed4c2d4e8044f649ff3956e8a506f3377819cf0e62af66e38` | 46755923593 |
| munaxa-school/admin (`testing-ccba295-nonprod`) | ccba295 | `sha256:efad5fa54ca0e573e4247064490e7d465077162de521dcde889f054a784e0801` | 46755923593 |
| munaxa-school/migrate | ccba295 | `sha256:9e49d4a857e498ba94332dd5cf25e82ba4993877cc86331a20602f164b268d54` | 46755923593 |

The AWS connector asked to sign in again during this thread, so ECR's own record was not read; the
digests come from the publish logs only [V logs, I ECR].

One new database migration: School `20261201140000_bus_trips` [V git diff]. No other product has a
new migration since its current Testing migrate pin.

## Repository changes (this PR)

- `infra/aws/stack/envs/nonprod.tfvars`: the 15 pins above; `identity_native_clients` gains
  `school-mobile`; `school_app_sign_in` with the Teacher and Driver returns and `test_schemes = true`;
  the image history comment shortened (every earlier Alpine pin was a D-SSL image).
- D-SSL retired: `infra/aws/stack/dssl-exception.tf`, `infra/aws/modules/image-exception-guard/` and
  `infra/aws/stack/tests/test_dssl_exception.py` deleted, and their two CI steps removed from
  `aws-terraform.yml`. All 89 D-SSL digests moved to `withdrawn-images.tf`, so `var.images` refuses
  them in Testing and production alike. One new `stack.tftest.hcl` run per D-SSL digest (89) proves each is
  refused, and the withdrawn-list count test now expects 101.
- Stage E manifest (`envs/nonprod.stage-e-tasks.json`) and the guard script's embedded copy
  (`scripts/aws/connector/e1-task-guard.py`): the new digests, plus `IDENTITY_NATIVE_SIGN_IN` and
  `IDENTITY_NATIVE_CLIENTS` on the Identity family. platform#281 turned native sign-in on without
  adding those two names, so the guard would have refused the live Identity revision after the next
  apply; fixed here. `stage-e-manifest.tftest.hcl` sets the same native clients, and
  `test_task_guard.py` now checks the manifest value against `nonprod.tfvars`.
- `envs/nonprod.expected-changes.json`: 21 task definitions replaced, no create, no destroy, no IAM,
  service or ALB change. The apply refuses any other plan.

Local checks [V]: connector script tests 164/164 OK (incl. task guard 65/65); expected-changes
declaration valid (21). Terraform tests run in CI only (the Terraform registry is blocked here).

## Owner steps [O]

1. Approve the waiting "apply" job of the AWS Terraform run (link in the thread). The plan must match
   the 21 declared changes before the job can wait for approval.
2. When you want to test: tell Claude "start Testing". At that start: arm the cleanup schedule, up,
   update the six Cloudflare records to the new load balancer name, run `school-migrate` (bus trips),
   then the bus tracking demo data and new APKs.
3. Optional: maps (`maps.munaxa.com`) need the two Cloudflare records and CloudShell step 2 from report
   2026-12-01-munaxa-maps; Testing works without them.

Microsoft and Google callbacks stay at `https://id.test.munaxa.com/api/auth/sso/callback`; no new
registration is needed for this update [I: the apps' email-first sign-in sends company sign-in through
Identity].

From 2026-12-08 no D-SSL guard exists any more, so nothing in Testing expires on that date.

## Applied (2 Dec 2026) [V]

- platform#292 merged as 9303c62 after all checks passed (one CI fix on the way: the withdrawn-list
  count test asked for one refusal run per new digest, so 89 runs were added and the count set to 101).
- AWS Terraform run [46824330420](https://github.com/munaxa/munaxa-platform/actions/runs/46824330420),
  nonprod, action apply. Plan job: "0 to add, 0 to change, 21 to replace, 0 to destroy", and "The plan
  matches the declared changes exactly (21 resource action(s))". Tamer approved the environment gate.
  Apply job: "Applied the saved plan of commit 9303c62", 06:46 UTC.
- Testing stays down (no up was run). Next start: arm the cleanup schedule, up, the six Cloudflare
  records, `school-migrate` (bus trips), bus demo data and APKs.
