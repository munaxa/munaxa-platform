# Addendum 02, 22 Dec 2026: connector keeps typed settings, database view guide, field name

## Owner asks (23:51-23:56 Amman) [V]

- "Why when i switch db type or data source the fields cleared?" Cause: the source, database type
  and read-method tabs were links that reloaded the page, which shows only saved settings.
  Owner then asked for the guide and the field name below, read as a yes to the fix.
- "add as readme file another file that describes how create view of a database on sql with code
  to setup the connector".
- "instead of 'Device user number' field make 'device employee number'".

## Built: [munaxa-work#197](https://github.com/munaxa/munaxa-work/pull/197), merged 6573688 [V]

- The tabs are buttons of the settings form: a switch posts what was typed, the page comes back
  with it (kept in the session once, never saved; typed passwords are not carried). Save works as
  before. The page still has no script (the settings site's CSP allows none).
- `DATABASE-VIEW-GUIDE.txt` installed next to `README.txt` (repo file
  `apps/connector/installer/database-view-guide.txt`): SQL to create a view with the connector's
  column names (`user_number`, `punch_time`, `in_out`, `device`, `user_name`) and a read-only login
  that can read only the view, for SQL Server (incl. Express), MySQL and PostgreSQL; how to turn on
  SQL logins and TCP/IP, instance or fixed port, firewall; the exact settings to type; the own-query
  form with `@last_sent`; troubleshooting. The example uses generic column names only, no site data.
- Field label "Device employee number" (Arabic "الرقم الوظيفي على الجهاز"), and the Employees check
  rule text to match.
- Checks: connector tests 32/32 (web test covers a switch keeping values and saving nothing), tsc
  clean, CI green (the phone build failed once on a Gradle download error, re-run once, passed).

## Installer [V]

New pre-release [attendance-connector-1.0.26](https://github.com/munaxa/munaxa-work/releases/tag/attendance-connector-1.0.26).
Installing it over the old one keeps the settings (they live in C:\ProgramData).
