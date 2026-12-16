# 16 Dec 2026: Testing started for the owner's test (Work app Apple-style look)

Owner request (Tamer, 16 Dec 05:31 UTC, 08:31 Amman): "Start testing".

## What was done [V]

| Step | Evidence | Result |
|---|---|---|
| AWS connector | Signed out at start; owner signed in again 05:43 UTC | OK (root, account 229251310592) |
| Changes since the 15 Dec stop | Work `7fc2156` ([work#172](https://github.com/munaxa/munaxa-work/pull/172), app look only: time card Home, ••• punch types, glass tab bar, Me from the picture, Munaxa pull to refresh). Identity, School, Control, Docs: nothing new. Platform: docs-only reports | No database, role or infrastructure change, so no owner Approve, no roles reseed and no Identity restart |
| Work builds | CI [49708883364](https://github.com/munaxa/munaxa-work/actions/runs/49708883364), APK [49708883284](https://github.com/munaxa/munaxa-work/actions/runs/49708883284), iPhone [49708883355](https://github.com/munaxa/munaxa-work/actions/runs/49708883355), publish [49711400339](https://github.com/munaxa/munaxa-work/actions/runs/49711400339) | All green |
| Testing deploy | Scheduled CD [49724994826](https://github.com/munaxa/munaxa-platform/actions/runs/49724994826) (05:16 UTC) had already moved the Work pins (work-api, work-admin, both portals, work-migrate, demo loader) | Success. Running work-api `munaxa-nonprod-work-api:37` = ECR `testing-7fc2156` |
| H-20 arm | connector `h20-session-cleanup-gate-and-arm.py` MODE arm, H = 2026-12-16T11:40:00Z (the script allows at most 6 hours ahead) | ARMED: P `...-p-20261216t1140`, S `...-s-20261216t1210`; all 8 gate checks true |
| Testing up | [run 49728960687](https://github.com/munaxa/munaxa-platform/actions/runs/49728960687) (hard_stop_utc 11:40) | Success (its migrations job is skipped on dispatch, as before) |
| Migrations by hand | RunTask identity-migrate:28, then work-migrate:33, control-migrate:8, docs-migrate:7, school-migrate:8 (SGs `*-migrate`) | All exit 0 (nothing new to apply expected) |
| Health | ELB target health | 11 of 11 target groups healthy |

## Phone apps [V]

Both built from Work `7fc2156`:

- Android: [munaxa-work-testing-1.0.44.apk](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-testing-1.0.44/munaxa-work-testing-1.0.44.apk)
- iPhone (unsigned, Sideloadly as in [the 11 Dec guide](../2026-12-11-work-iphone-app/01-WINDOWS-INSTALL-GUIDE.md)): [munaxa-work-iphone-testing-1.0.58.ipa](https://github.com/munaxa/munaxa-work/releases/download/work-mobile-iphone-testing-1.0.58/munaxa-work-iphone-testing-1.0.58.ipa)

## What is new for the owner to test

- Work app Apple-style look (work#172): burgundy time card Home with the live clock and today's shift, one punch button plus a round ••• button for all 8 punch types, quick action cards, floating glass tab bar (Home, Leave, Pay, Team), Me opens from the picture top right, Munaxa pull to refresh.
- Forgotten clock-out fix (work#171) was already on Testing yesterday.

## sync.munaxa.com [O]

Unchanged from 15 Dec: the fingerprint connector needs the owner's Cloudflare CNAME `sync` to
`testing-edge.munaxa.com` (Proxied) and a Configuration Rule SSL = Full for that host.

## Auto-stop

Testing stops by itself at 11:40 UTC (14:40 Amman), second try 12:10 UTC. A longer session needs a
new arm later (no more than 6 hours ahead each time). Later stop or extension = addendum in this folder.
