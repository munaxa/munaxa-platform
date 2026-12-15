# Fingerprint connector settings website: design mockups (15 Dec 2026)

Thread: "Design fingerprint connector settings page". Owner (Tamer) asked on 15 Dec 2026 at 09:16 UTC: "Show me the configuration website before create".

**Status: MOCKUPS ONLY. Nothing is built.** No code changed in any repository. The owner rule (2 Dec) still applies: nothing gets built until Tamer approves. A decision card is waiting for him in the thread.

## What the connector is [R]

Work will take attendance from fingerprint devices in two ways:

- **A. Direct push.** The device sends punches straight to Munaxa (ZKTeco ADMS / iclock push). No connector is needed.
- **B. Munaxa Attendance Connector.** This is for companies whose fingerprint software (ZKTime, ZKTime.NET, ZKBio Time and similar) keeps punches in a database on their own server: Access `.mdb`, SQL Server, MySQL or PostgreSQL. The connector runs on that server and sends new punches to Munaxa Work.

Owner decisions on 15 Dec (through the coordinator):

- It runs as a background Windows service with no app window. Its settings are a small website opened in a browser on a local port (`http://localhost:8765`). On that website you set the database connection, the Munaxa address, the connection key and how often to sync.
- It uses no code-signing certificate. Owner's reason: it is installed once and runs anyway.
- One number per employee: the number on the device comes from the employee number.
- Layout (owner confirmed "service and api ... in node"): one Node/TypeScript Windows service, packed as a single `.exe`. The service runs both the sync and the local settings website and its API. Work gets a new API that receives the punches.

Design rules in the mockups:

- The website opens only on the computer it runs on. It is password protected.
- It only reads the customer's database and never writes to it.
- The address is `https://sync.munaxa.com`, not an IP.
- Each site gets its own connection key, made in Work admin.

## Update 15 Dec 09:23 UTC: owner's sample settings

Tamer sent a photo of the settings file of a connector already used by a company, and said ours should have the same settings. We use the list of settings as ideas only (owner rule of 2 Dec: no copying of code, assets or branding). The photo is not stored in this public repo. What was added or confirmed:

| Setting in the sample | Where it is in Munaxa's design |
|---|---|
| Host name (with SQL instance), database, user, password, port | Database screen (4) |
| View name | Database: "A view or table" (4) |
| Encrypt, trust server certificate, lowest TLS version | Database: "Secure connection" (4) |
| Access file path + query (Att2000) | Database: Access file + "Your own query" (4b) |
| ZKBio web, BioStar 2 (with events), Matrix COSEC, Keytech logins | "Where punches come from" + Other system (4c) |
| Source type, database type | Same two pickers (4) |
| Company code + key + URL | Munaxa connection (5): the per-site key already says which company and site, so no separate company code |
| Run every (minutes) | Sync settings (6): 1, 5, 10, 15, 30 or 60 minutes |
| Start time | Sync settings (6): "Start from" date. **[U]** The sample's `start_time: "1"` meaning is unknown, so it needs the owner's confirmation. |

## Screens (English and Arabic, light theme)

They use the Work colours and the new "Daylight split" sign-in look (merged 14 Dec), with the faint M always on the physical right. "Munaxa" stays in Latin letters in Arabic. Images are in [screens/](screens/), and the overview sheets are [0-overview-en.png](screens/0-overview-en.png) and [0-overview-ar.png](screens/0-overview-ar.png).

| # | Screen | What it shows |
|---|--------|---------------|
| 1 | First run | Set a password (10+ characters). If the password is forgotten, an administrator on the computer can reset it. |
| 2 | Sign in | Password only. "Only this computer can open this page." |
| 3 | Status | Service running. Last and next sync, punches sent today, how many are waiting to send while offline. A warning when device users don't match an employee. Database and Munaxa connection health, the last syncs, and Sync now / Pause sync buttons. |
| 4 | Database (view) | Where punches come from: Database, ZKBio Time (web), BioStar 2, Matrix COSEC or Keytech. Database type, server (with instance, e.g. `HR-PC\SQLEXPRESS`), port, database, user and password. Secure connection (encrypt, trust the server certificate, lowest TLS version TLS 1.2). What to read: Ready-made (ZKTime/ZKBio), A view or table (e.g. `attlog`) with column picks, or Your own query. Test connection and a preview. |
| 4b | Database (own query) | Access file (`att2000.mdb`) with a SELECT that returns `user_number`, `punch_time`, `in_out`, `device` and uses `@last_sent`. Only SELECT is allowed. Run query and see the result. |
| 4c | Other system | BioStar 2 address, user, password, trust certificate, and which events to read (fingerprint, card, face). ZKBio Time, Matrix COSEC and Keytech use the same page. |
| 5 | Munaxa connection | Address, connection key, optional proxy, Test connection (shows company, site and when the key was made), and steps for getting a key in Work. |
| 6 | Sync settings | Interval (1 to 60 minutes) and start date. Send old punches once (skips punches Munaxa already has). Keep punches for up to 30 days when offline. The port, and local-only, which is always on. |
| 7 | Employees check | Device users matched and not matched against Work employees. The number rule (EMP-2023-000004 becomes 2023000004 on the device) and how to fix a mismatch. |
| 8 | Activity log | Syncs, problems (offline, then back online), settings changes. Kept 90 days. Download log. |

All names, numbers and punches in the mockups are sample data.

## Open points for the build [U]

1. **Device number length.** Taking the letters and dashes out of an employee number gives 10 digits (2023000004). Some older ZKTeco firmware accepts only 9 digits for the user number. This has to be checked against the customer's devices before building. A fallback rule may be needed (for example a shorter number set in Work for each employee).
2. **Other systems.** ZKBio Time web, BioStar 2, Matrix COSEC and Keytech are read through their own web APIs. Each one needs its API checked before building. BioStar 2 is drawn. The others reuse the same form.
3. **Table mapping presets.** The ZKTime column names in the mockup are the usual ZKTime.NET ones and still have to be checked against real customer databases. The ZKBio Time preset has not been mapped yet.
4. **Work side.** These are not drawn yet: the Work admin page that makes connection keys (Attendance, Fingerprint devices, Connection keys) and the receiving API. They would be designed after the owner approves this design.
5. **Password reset.** The mockup says an administrator on the computer resets the password "from the guide". The exact way to reset it is not designed yet.

## Files

- Screens: `screens/` (20 screens at 1440 wide, plus 2 overview sheets).
- Generator (HTML + Playwright): in the project's files under `designs/2026-12-15-fingerprint-connector/html/`.
