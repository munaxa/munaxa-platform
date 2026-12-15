# 15 Dec 2026: Testing started for the owner's test (passkeys, new sign-in look, fingerprint connector)

Owner request (Tamer, 15 Dec 12:14 UTC, 15:14 Amman): "We will start testing, what to do?"

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| AWS connector | Signed out at start; owner signed in again 12:17 UTC | OK (root, account 229251310592) |
| App builds on main | Work `8b741fa` CI [49533049883](https://github.com/munaxa/munaxa-work/actions/runs/49533049883) + publish [49535178895](https://github.com/munaxa/munaxa-work/actions/runs/49535178895); Identity `7d090d1` CI [49267862311](https://github.com/munaxa/munaxa-identity/actions/runs/49267862311) + publish [49268496385](https://github.com/munaxa/munaxa-identity/actions/runs/49268496385); School `8bcaea3` publish [49267871757](https://github.com/munaxa/munaxa-school/actions/runs/49267871757); Control `0aec28d`, Docs `cd02199` unchanged | All green |
| Platform change | [platform#464](https://github.com/munaxa/munaxa-platform/pull/464) merged `edbdf48`: `connector_host = "sync.munaxa.com"` (listener rule 48, `POST /api/v1/connector/*` to work-api, only while the edge is on) and the apply intent for the two refused task definitions | Checks green, merged under the standing merge rule |
| Guarded apply | [aws-terraform run 49540196569](https://github.com/munaxa/munaxa-platform/actions/runs/49540196569), owner Approve twice (plan, then apply), ~13:21 UTC | Success: identity and work-api task definitions replaced (platform#448 `TRUST_PROXY_HOPS`, platform#457 passkeys) |
| Testing deploy | [run 49549794978](https://github.com/munaxa/munaxa-platform/actions/runs/49549794978) | Success. Pins in `nonprod/testing-images.json` checked against ECR tags: work_api `testing-8b741fa`, identity_api `testing-7d090d1`, school_api `testing-8bcaea3` |
| H-20 arm | connector `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-15T17:00:00Z | ARMED: P `...-p-20261215t1700`, S `...-s-20261215t1730`; all 8 gate checks true |
| Testing up | [run 49550551581](https://github.com/munaxa/munaxa-platform/actions/runs/49550551581) (hard_stop_utc 17:00) | Success (its migrations job is skipped on dispatch, as before) |
| Migrations by hand | RunTask identity-migrate:28, work-migrate:32, control-migrate:8, docs-migrate:7, school-migrate:8 (SGs `*-migrate`) | All exit 0. Work log shows `20261215100000_attendance_fingerprint_connector` applied |
| seed-work-roles | work-demo-account:25 override `seed-work-roles.mjs --organisation munaxa-group --testing-personas --environment testing`, owner variables unset, `IDENTITY_BASE_URL=https://id.test.munaxa.com`, SG db-admin | Exit 0 |
| Loader secret | Restored for the seed task to start, then DeleteSecret with a 30-day window | Deletion again 30 days out. Value never read |
| Identity restart | ECS force new deployment | New task healthy; task definition identity:32 carries `IDENTITY_PASSKEYS`, `IDENTITY_PASSKEY_WEB_ORIGINS`, `IDENTITY_PASSKEY_ANDROID_APPS`; work-api:36 carries `TRUST_PROXY_HOPS` |
| Health | ELB target health | 11 of 11 target groups healthy |
| Rule 48 | ELB DescribeRules | host `sync.munaxa.com`, method POST, path `/api/v1/connector/*` present |

## Phone apps [V]

Both built from Work `8b741fa` (includes the new "Daylight split" sign-in, passkeys work#168, and the 14 Dec fixes):

- Android: [munaxa-work-testing-1.0.42.apk](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-testing-1.0.42/munaxa-work-testing-1.0.42.apk) ([run 49538154732](https://github.com/munaxa/munaxa-work/actions/runs/49538154732))
- iPhone (unsigned, install with Sideloadly as in [the 11 Dec guide](../2026-12-11-work-iphone-app/01-WINDOWS-INSTALL-GUIDE.md)): [munaxa-work-iphone-testing-1.0.53.ipa](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-iphone-testing-1.0.53/munaxa-work-iphone-testing-1.0.53.ipa) ([run 49538162138](https://github.com/munaxa/munaxa-work/actions/runs/49538162138))

## sync.munaxa.com (fingerprint connector address) [O]

The ALB rule exists. DNS is an owner action in Cloudflare (the name is not on the ACM certificate,
so Cloudflare must proxy it):

1. DNS record: CNAME `sync` to `testing-edge.munaxa.com`, Proxy status **Proxied** (orange cloud).
2. Configuration Rule: when Hostname equals `sync.munaxa.com`, SSL = **Full** (Cloudflare to AWS stays
   encrypted; the AWS certificate is for `*.test.munaxa.com`, so "Full (strict)" would refuse it).

Until both are done the connector cannot reach Testing; nothing else depends on them.
Note: `sync.munaxa.com` is also the connector's Production default. When Production exists, the
record moves to the Production edge.

## What is new for the owner to test (since 14 Dec)

- Passkeys sign-in (identity#81, work#168, school#62) and the new light "Daylight split" sign-in look on the web and in the Work app.
- Work speed and security fixes (work#164): faster admin Home, /me and /team; per-page script policy.
- 14 Dec owner fixes (work#163, #165): app list pickers, missed-punch fix requests, admin cards/tables, Home payroll steps, leave type Delete (stops new days).
- Fingerprint devices (work#170): Attendance > Fingerprint devices, connection keys; Windows connector [1.0.12](https://github.com/munaxa/munaxa-work/releases/tag/attendance-connector-1.0.12).

## Speed re-check

Handed to the thread "Check Work website speed and access security" at ~14:00 UTC (this
container cannot reach `*.test.munaxa.com`). Its results go in its own report folder. The
Cloudflare shield stays off unless the owner turns it on.

## Auto-stop

Testing stops by itself at 17:00 UTC (20:00 Amman), second try 17:30 UTC. The evening backstop runs at 19:17 UTC.
