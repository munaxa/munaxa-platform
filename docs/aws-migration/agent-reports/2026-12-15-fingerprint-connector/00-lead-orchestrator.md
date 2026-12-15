# Fingerprint Attendance Connector: build

Date: 15 Dec 2026. Thread: "Build fingerprint attendance connector".
Owner approval: Tamer, 15 Dec 09:25 UTC, "Approve" on the settings-website mockups in
[2026-12-15-fingerprint-connector-design](../2026-12-15-fingerprint-connector-design/00-lead-orchestrator.md).

**Result:** built and merged in munaxa-work PR #170 (branch `claude/project-thread-mib97d`).
Independent security review: [platform#462](https://github.com/munaxa/munaxa-platform/pull/462)
(folder `2026-12-15-fingerprint-connector-security-review/`), 0 open Critical, High or Medium.
**Nothing is deployed.** Testing stays off.

## What was built

### 1. The connector (munaxa-work `apps/connector`)

- A Node/TypeScript Windows service, packed as one `.exe` (esbuild bundle and Node single
  executable), run by WinSW 2.12.0 (pinned by SHA-256) as the virtual account
  `NT SERVICE\MunaxaAttendanceConnector`, installed by an Inno Setup installer. No code signing (owner).
- Local settings website on `http://localhost:8765`, English and Arabic ("Munaxa" stays Latin), for
  this computer only: Host and Origin checks, CSRF token, password (scrypt), sign-in pacing,
  first-run password set, `reset-password` command for an administrator.
- Sources (read only): SQL Server, MySQL, PostgreSQL, Access (`.mdb`/`.accdb`, ready-made table,
  view or own query), ZKBio web, BioStar 2. Matrix COSEC and Keytech are shown as "coming later".
  Secure connection settings: encrypt, trust server certificate (private hosts only), minimum TLS 1.2.
  Own queries are checked against a deny list; a database login that can write is refused.
- Every N minutes it reads a 7-day window (2-day overlap), keeps readings in a local SQLite queue
  while offline, and sends them over HTTPS to `https://sync.munaxa.com` in batches of at most 200
  readings and 90 kB. Secrets are encrypted at rest (AES-256-GCM, key file readable only by the service and administrators); the data folder must be
  owned by SYSTEM/Administrators and not writable by ordinary users, or the service refuses to start.
- CI workflow `attendance-connector.yml`: tests on Linux; Windows job builds the `.exe` and installer,
  installs silently and checks the service account, settings page and folder rights; a pre-release
  is published from main only.

### 2. Work receiving API (`apps/api/src/fingerprint`)

- `POST /api/v1/connector/hello`, `/numbers`, `/punches`, header `x-munaxa-connector-key`.
- Key format `mxk_<tenant and key ids>_<secret>`; only the SHA-256 digest is stored. Per-key rate
  limits (120/min, numbers 60/hour), licence gate, tenant row-level security.
- Readings are stored as source Fingerprint at their real time, idempotent per key and reading,
  merged with an app punch at the same moment. Phones still have no offline punching.
- Unknown numbers go to an HR list (capped at 2,000 per key).

### 3. Work admin: Attendance > Fingerprint devices

- Make and revoke connection keys (shown once), see each connector's last contact and version.
- Unmatched numbers list; "own numbers" switch and per-employee device number (one per employee).
  Every Delete asks for confirmation; tables use the shared table style.

## Owner decisions during the build (15 Dec, UTC)

- 10:37 Tamer asked why names are sent and suggested matching by name. Answer: matching is by
  number; the name is only shown to HR, because names are not unique and are spelled differently.
  Name matching was not built.
- 10:38-10:40 "It should send employee number as it in the table, some companies have (xxx222,
  222, xxxx22)" and "When employee number is xxx222, and the machine only identify 222 it will
  fallback to it". Built: the number is sent exactly as the device table holds it (letters, digits,
  `. _ / -`, up to 32 characters). Matching:
  1. the same employee number, letter case ignored;
  2. otherwise the same digits with leading zeros ignored, only when one of the two numbers has no
     letters (222 fits xxx222, yyy222 does not), and only if exactly one current employee fits.
     Anything else goes to the HR list.

## Security review

Report in platform#462. First pass 0 C, 0 H, 3 M, 6 L; all fixed (`88e28f6c`, `850844a8`).
Number-matching addendum: N-1 Medium (letters ignored by the digits fallback) and N-2 Low (own
numbers unique only case-sensitively) fixed in `166c5c67`. Open: **L-4 owner residual**, making a
connection key needs no fresh sign-in (Work has no re-authentication signal; owner ruled on 9 Dec
against a second sign-in for setup codes). Info I-3: any local user can set the first password
right after install, until it is set.

## Open points

- BioStar 2 event codes and the ZKBio REST calls are written from public documentation and are not
  yet checked against a real system.
- Matrix COSEC and Keytech: "coming later".
- The `start_time` field in the owner's sample settings is not mapped; the connector uses a
  "Start from" date instead.
- Older ZKTeco devices take at most 9 digits: use the "own numbers" setting for those companies.
- Deploy: `sync.munaxa.com` must be routed to the Work API, and migration `20261215100000` applied.
