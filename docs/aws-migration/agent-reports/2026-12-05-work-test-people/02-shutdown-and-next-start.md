# Addendum: Testing shut down 5 Dec evening, and the one-run start for the next test

Owner, 5 Dec 20:00 UTC: "Shut down the test for today, and make sure all are in the test tomorrow, fix what need to fix and merge".

## Shutdown

- `aws-session down` run 47562888835 stopped the database but **refused** the rest: the plan also replaced `aws_ecs_task_definition.db_admin[0]` and `module.work_api[0].aws_ecs_task_definition.this`, from platform#359 (Work push notifications, work-api secret version f3eaaee9) merged but not applied. Same lesson as 3 Dec.
- Fix: platform#361 took #359 back (d107c28), `down` run 47564672875 **succeeded**, platform#363 re-landed it (7a0a34f) with `nonprod.expected-changes.json` declaring exactly those two task-definition replacements.
- Checked in AWS at about 20:35 UTC: cluster munaxa-nonprod 0 services, 0 load balancers, RDS munaxa-nonprod-pg stopped.

## Merged today and going into the next start

| Change | Where |
|---|---|
| Phone test fixes: approvals count, waiting step, leave in days, approvers sheet + cancel | munaxa-work#112 94a8744 |
| Push notifications (FCM) and its Testing switch | munaxa-work#113 178e575, #117; platform#363 (re-land of #359) |
| Usual leave types, day and hourly (admin button) | munaxa-work#115 b106c3a |
| Claims open like leave in the app; managers answer claims on My team | munaxa-work#116 |
| Loader section `leave-types`: adds those types to Munaxa Group without a click | munaxa-work#118 a651c91 |

## Start, in one run, when the owner says start

1. Dispatch `aws-terraform.yml` nonprod **apply**; the intent check must show the 2 declared replacements; **owner Approve**.
2. Dispatch `testing-deploy.yml` (moves Work to the newest published image, at or after a651c91).
3. Arm H-20 (P/S for the owner's test window), `aws-session up`, then Database migrations (by hand if the job is skipped on dispatch).
4. Loader: MFA reset for the loader and the approver, then `load-mobile-test.mjs` with `ONLY=leave-types,check` (adds the 15 usual types; the rest of the data is already there).
5. Send the owner the new app build that carries push (from the push thread) and the ready message.
