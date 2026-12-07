# 05: 7 Dec afternoon Testing session (owner "Start testing", 11:12 UTC)

Thread "Fix Work issues from today's test". Brings Testing up with work#124 (Work `25322e1`) and identity#71
(Identity `fa72490`), and gives everyone 2026 Annual leave days from the new yearly-days rule.

| Step | Result |
| --- | --- |
| testing-deploy dispatch | Run 47808080142 succeeded (new Work and Identity images, task definitions updated while down) |
| H-20 arm | Gate passed (all 8 checks). P `munaxa-nonprod-session-cleanup-p-20261207t1700`, S `...-s-20261207t1730` armed. Hard stop 17:00 UTC (20:00 Amman) |
| aws-session up | Run 47808532910 succeeded, hard_stop_utc 2026-12-07T17:00:00Z |
| Migrations by hand | identity-migrate:18, control:8, docs:7, school:7, work-migrate:16 (image `testing-25322e1`). All exit 0. Work gets `20261207100000_leave_advance` and `20261207120000_leave_yearly_days` |
| seed-work-roles | work-demo-account:15 (Identity `fa72490`) override `seed-work-roles.mjs --organisation munaxa-group --testing-personas --environment testing`, env `IDENTITY_BASE_URL=https://id.test.munaxa.com`. Exit 0 |
| Identity restart | Forced deployment, new task healthy |
| Health | 11 of 11 target groups healthy |
| APK | `work-mobile-testing-1.0.16`, built automatically from `25322e1` |
| Loader | operator-cli `mfa-reset --apply` before each loader run (references `work-leave-year-7dec-2..5`). Loader secret restored, then back in scheduled deletion (6 Jan 2027). Value never read |
| Yearly days | Annual rule `demo-annual-policy`: bands 0 years 14 days, 5 years 21 days, carry-over unlimited (version 4) |
| Start leave year 2026 | Recalculation, closure of 2025 (0 employments, nothing carried), accrual run 2026-01-01..2026-12-31: 27 examined, 27 written, 0 refused |
| Test data correction | The demo data already held a 2026 `opening` grant for 26 people, so balances doubled. 26 adjustments (reason `test-data-correction`, effective 2026-01-01) removed exactly each opening grant. Balances now equal the accrual (part-year joiners prorated) minus leave taken. Reem back to 1 day |

Lessons:
- A migrate or one-off task needs `assignPublicIp: ENABLED` (no NAT, no interface endpoints). Without it the task
  fails with "unable to pull secrets ... context deadline exceeded".
- `operator-cli mfa-reset` needs `--organisation` and `--apply` (otherwise a dry run).
- Leave adjustment `reasonCode` uses hyphens only (`^[a-z0-9][a-z0-9-]{0,62}[a-z0-9]$`).
- The demo company's opening grants and the new accrual run add up; a real customer starting from yearly days does
  not have opening grants, so this applies to Testing data only.
