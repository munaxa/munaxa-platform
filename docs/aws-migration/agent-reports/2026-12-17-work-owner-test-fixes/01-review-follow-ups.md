# Addendum 1: review follow-ups (17 Dec 2026, evening)

Tamer approved fixing both open Lows from the security review of work#184 (19:54 UTC, "Sure").

- Pull request: munaxa/munaxa-work#185, merge commit `1ff77e8`
- Migration: `20261217200000_pay_setup_history`. Not deployed (Testing off). The next Testing start runs it together with `20261217120000_payroll_result_checks`.

## L-1: pay setup changes are kept

- New append-only table `compensation_setup_change` (tenant-scoped, row-level security, check on subject kind).
- "Change" on a pay item (name, tax and Social Security treatment, prorated) or on a pay plan's name writes one row with only the fields that changed, before and after, who and when. No row when nothing changed. A change refused for an old read writes nothing.
- New read: GET /compensation/setup-changes (compensation.read), the latest 100.
- Settings > Pay > History now starts with "Changes to pay setup": when, who (by name), which pay item or plan, and each change as "before → after" in plain words.
- Test: changing a pay item's treatment shows the old and new treatment and who changed it.

## L-2: only payroll approvers tick employees as checked

- Ticking needs `payroll.approve`; seeing the ticks still needs `payroll.read-result`.
- Taking a tick off keeps the row, marked removed with who and when. The unique index on a result is now partial (live ticks only), so a new tick after that is a new row.
- The tick's tooltip says "Checked by NAME on DATE (UTC)".
- Test: someone who sees pay but cannot approve payroll can read the ticks and cannot tick.

## Checks

- Green: Lint · Typecheck · Test · Build, Mobile, Standards · Architecture · Localization, Product isolation.
- Red: Images (api, migrate, admin), on the first run and on a retry at 22:18 UTC. The Alpine package mirror offered only busybox 1.37.0-r31, while `apps/api/Dockerfile` pins the CVE-fixed 1.37.0-r34. This PR does not touch the Dockerfile; main passed the same check at 13:28 UTC. Images is not a required check.
- Owner picked "Merge now, fix build apart" (17 Dec 22:51 UTC). The busybox pin must be fixed before the next Testing image build; the pin was not lowered to the older, unpatched version.
- Not deployed. Next Testing start: 1 more migration (`20261217200000_pay_setup_history`).
