# Fingerprint Attendance Connector: independent security review

- Date: 15 Dec 2026
- Reviewed: munaxa-work#170 (draft), branch `claude/project-thread-mib97d`, first at `7ca93b6`, fixes re-checked at `88e28f6`
- Requested by: the build thread "Build fingerprint attendance connector" (the owner approved the design at 09:25 UTC on 15 Dec; design report [2026-12-15-fingerprint-connector-design](../2026-12-15-fingerprint-connector-design/))
- Method: code read plus local probes. The settings website was started in-process (Host, CSRF, concurrent sign-ins), the form and query checks were called directly, and key parsing was tested. Connector tests: 29/29 pass, typecheck clean. Nothing was deployed and no AWS calls were made.
- The reviewer does not merge work#170.

## Result

**First pass (`7ca93b6`): 0 Critical, 0 High, 3 Medium, 6 Low, 5 Info.**
**After the fixes (`88e28f6`, then `850844a`, see [01](01-re-review-850844a.md)): 0 open Critical/High/Medium. 1 Low remains: L-4 (owner residual).**

## What was checked and holds [V]

- **Cross-tenant injection through the key.** The `mxk_` key holds the tenant and key ids, but they only say where to look. The key row is read in that tenant's context under RLS, and the SHA-256 digest of the 32-byte secret is compared in constant time. A key whose tenant part was swapped for another company parses, but finds no key there and gets a 401.
- **Revocation.** Every request reads `revoked_at is null` (no cache), so a revoked key stops at its next call.
- **62-day backlog.** `keyedDevice` reaches the domain only from the connector service, and only with source `device`. The generic `POST /attendance/events` DTO rejects the field (`forbidNonWhitelisted`), and phones still get at most 24 h. Future-dated readings are re-timed to the server's receipt. A punch into a locked day raises the existing `late_event_after_approval` warning.
- **DNS rebinding and CSRF on the local site.** It listens on 127.0.0.1 only. Any Host other than `localhost:<port>` or `127.0.0.1:<port>` gets 421. Posts need the session CSRF token, the Origin/Sec-Fetch-Site check and a SameSite=Strict cookie. The CSP allows no script, all output is escaped, and the CSV export guards against formulas.
- **Secrets.** The connection key and DB/web passwords are sealed with AES-256-GCM and never shown back (only the last 4 characters of the key). The Work admin shows a new key once, through the 60 s httpOnly flash cookie.
- **Transport.** Munaxa is reached over HTTPS only, with the certificate always checked. Plain http is allowed only to localhost. The company proxy uses CONNECT, with TLS end to end.

Addendum [02](02-addendum-number-matching.md) covers the owner's later change to send device numbers as the table holds them (N-1 Medium, N-2 Low, both fixed in `166c5c6`).

## Findings

| ID | Severity | Finding | Status at `88e28f6` |
|---|---|---|---|
| M-1 | Medium | The service ran as LocalSystem, so whoever held the settings password could make SYSTEM open any path: an Access file path including UNC, and `IN '\\host\share\x.mdb'` in an own query. That reads files only SYSTEM can read and sends the computer account's NTLM to a remote host. | **Fixed.** The service runs as `NT SERVICE\MunaxaAttendanceConnector` (sc config), with Modify on the data folder only. The Access file must be a local drive path, checked in the form and at read time. Access own queries refuse `IN '...'`, `DATABASE=`, `[;` and `\\`. Probes: UNC, `//`, `\\?\` and `\??\UNC` are refused. |
| M-2 | Medium | The own-query check accepted statements whose side effects a rollback cannot undo, run with a DB login that an IT person typed: `OPENQUERY` (a linked server runs any statement), `dblink_exec`, `lo_export`, `pg_sleep`, `nextval`, `LOAD_FILE`. | **Fixed.** The deny list now also covers openquery/openrowset/opendatasource, xp_/sp_, dblink, lo_, pg_read/pg_write, sleep/benchmark/waitfor, load_file/outfile, nextval/setval, lock and `for update`. Before every read and test, the login is checked and refused when too powerful: SQL Server sysadmin/db_owner/db_datawriter/db_ddladmin/CONTROL SERVER, PostgreSQL superuser/createrole/createdb/bypassrls, MySQL write grants. Postgres and MySQL also run in read-only transactions. Residual Info: functions such as `query_to_xml` still pass, but they run read-only with a login that is not powerful. |
| M-3 | Medium | Changing the Munaxa address kept the saved key, so "Test" could send the connection key to any HTTPS server. The ZKBio/BioStar password and the DB password had the same problem. | **Fixed.** When the address, kind, engine, server or port changes, the secret must be typed again (`form.retypeSecret`). Verified with the probe. |
| L-1 | Low | The 5-try sign-in lock was bypassed by parallel requests: 40 sent at once were all checked and nothing locked. | **Fixed.** Password checks now run one at a time. |
| L-2 | Low | The data folder's owner was not reset and its parent `ProgramData\Munaxa` was not locked, so a standard user who created the folder before install kept WRITE_DAC. | **Fixed.** The installer sets the owner to Administrators on both folders and removes inheritance; on the parent, Users can only read. The service refuses to start when the owner is not SYSTEM, Administrators or TrustedInstaller, or when a broad SID can write. CI checks the service account and the ACL. |
| L-3 | Low | `POST /connector/numbers` took 3000 arbitrary numbers per call, stored every miss with no cap, returned names and employee numbers, and had no per-key limit or licence check. A stolen key could list all staff quickly and flood HR's list. | **Fixed.** Per-key limits (120 calls a minute; numbers 60 calls an hour), `licensing.admit` on numbers, at most 500 numbers per call, and at most 2000 unmatched rows per key. Info: once the cap is reached, numbers already on the list stop getting count updates. |
| L-4 | Low | Making a connection key asks for no fresh sign-in, although the key writes trusted punches for everyone, up to 62 days back. | **Open, owner residual.** Work has no fresh-sign-in signal. The builder cites the owner's 9 Dec rule not to make admins sign in again for setup codes, and will list it for the owner. |
| L-5 | Low | "Trust self-signed certificate" for ZKBio/BioStar also worked for internet hosts. | **Fixed.** It is allowed only for private hosts (RFC 1918, loopback, link-local, ULA, single-label names, .local/.lan/.internal/.home.arpa), checked in the form and at runtime. Probes: 8.8.8.8, 100.64/10, `::ffff:8.8.8.8` and 172.32.x are refused. |
| L-6 | Low (reliability) | Work's JSON body limit is 100 KB, but 3000 numbers come to about 165 KB, so the Employees check would get a 413. | **Fixed in `850844a`** ([01](01-re-review-850844a.md)): requests are now also split by byte size, under 90 KB. At `88e28f6` it was partly fixed: the connector sent 300 numbers or 200 readings per call. In the worst case (128-character device names and 120-character names in Arabic or CJK text), 200 readings can still reach about 180 KB. Suggested to the builder: split batches by byte size, or raise the limit on `/api/v1/connector` only. |
| I-1 | Info | By the owner's rule a keyed device is trusted. So the settings password, or write access to the vendor database, can create punches for any employee up to 62 days back (an own query can SELECT literal rows), and HR sees no flag. Flagging fingerprint punches that arrive more than 48 h late would be an owner decision. | Owner call |
| I-2 | Info | A key's work site does not limit which employees it may punch for. | Design |
| I-3 | Info | After install, or after `reset-password`, any local user on that PC can set the first settings password. | Accepted |
| I-4 | Info | Reloading the page within 60 s shows the new key again from the flash cookie, the same as setup codes. | Accepted |
| I-5 | Info | CI installs Inno Setup from Chocolatey without a pinned version. | Open |

## For the owner [O]

- L-4: making a connection key does not ask the admin to sign in again. This matches your 9 Dec rule for setup codes.
- I-1: fingerprint punches are fully trusted up to 62 days back, as you decided. Work could show HR the ones that arrive late, but that would be a new feature, so it needs your OK first.
