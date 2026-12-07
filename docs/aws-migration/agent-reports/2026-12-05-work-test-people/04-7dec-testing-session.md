# 04: 7 Dec Testing session (web pages live)

Owner "Start the test" at 05:34 UTC (08:34 Amman). Owner "stop testing" at 09:00 UTC.

| Step | Result |
|---|---|
| Testing deploy dispatch 47757454197 | Nothing to change: Work 844582e, Identity 707d6e5, School 14c8125, Control 0aec28d, Docs cd02199 |
| munaxa-platform#369 merged c34d8b6 | Portal pins (Work 8d4fbe9), nonprod intent of 23 changes, bootstrap imports for the two ECR repositories |
| aws-terraform nonprod apply 47759949105 (owner Approve) | The plan matched the 23-change intent, which was written from the code before any plan. Applied |
| H-20 arm | P 12:50 UTC, S 13:20 UTC. The gate passed |
| aws-session up 47767689253 | Succeeded |
| Migrations by hand | identity-migrate:17, control:8, docs:7, school:7, work:15. All exit 0 |
| seed-work-roles | Ran on work-demo-account:14 (Identity 707d6e5) with a command override, plus env `IDENTITY_BASE_URL=https://id.test.munaxa.com`, which the script now requires as a target check. Exit 0 |
| Identity restart | Forced deployment, so the role definitions reload. New task healthy |
| Health | 11 of 11 target groups healthy, including `work-employee-portal` and `work-manager-portal` |
| Loader secret | Restored for the seed only, then back in scheduled deletion (6 Jan 2027). Its value was never read |
| Owner stop, 09:00 UTC | aws-session down 47785795702. P and S disarmed after the down |

Notes:
- The AWS connector re-sign-in reached the session only after the owner posted in the thread itself.
- The `aws-session` Database migrations job is still skipped on dispatch. Migrations ran by hand.
