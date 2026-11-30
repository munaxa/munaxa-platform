# School on Testing: 29 Nov 2026 session and closure

Owner decision 26 Nov 21:30 UTC, "Yes, and all School Testing steps". Shared session with Work, 29 Nov 2026.

## Done

| UTC | Step | Evidence |
| --- | --- | --- |
| 08:10 | Testing up (run 46240345690), H-20 P/S armed for 13:30/14:00 | workflow run |
| 08:1x | db-admin (4 products), school-migrate, identity-migrate rev 7, docs-migrate rev 3, docs-api redeploy (E-1 guard) | all exit 0 |
| 08:1x | account-email-verified apply; school-provision `munaxa-demo` (school, 20 roles, admin SchoolAdmin signing in with Munaxa); one-run secret deleted 08:19 | task exit 0 |
| 08:54 | Owner: School sign-in through Munaxa Identity works (school code `munaxa-demo`) | owner message |
| 09:15 | Owner issued the School credential in Control and stored it with `school-testing-secrets.sh replace-key CONTROL_PLANE_TOKEN` (platform#212 `2c39130`): school-api version 98f608eb AWSCURRENT | metadata only, value never read |
| 09:29 | Scheduled backstop run 46247661506 (cron `47 1`, 7h42m late) took Testing down mid-session | run log |
| 09:56 | School re-pin combined with Work's declaration: platform#215 `a041246` | PR |
| 10:47 | Fix: a late scheduled `down` leaves a live session to its own armed P and S: platform#219 `9caaeb7` (`scripts/aws/session-live-check.sh`, job `live`, 9 tests) | PR |
| 13:15-13:54 | One combined apply coordinated by this thread: #225 Control credential delivery `311d601`, #223 company sign-in `022c9ae`, #226 password reset `fbccf53` (21 declared changes) | PRs |
| 13:58 | Combined apply run 46269923505 SUCCEEDED (owner gate). Verified: school-api rev 2 (98f608eb), identity rev 8 (6619f4e2), work-api rev 2, control-api rev 4, docs-api rev 8, db-admin rev 6; nothing running | connector read |
| 30 Nov | School running on Testing in the combined roll (coordinator) | coordinator |

## Notes for later

- Since platform#225, CONTROL_PLANE_TOKEN for Docs, Work and School comes from per-product token secrets that Control writes. After each new up, the owner issues credentials in Control and the product services restart (credential delivery thread). The School credential in school-api 98f608eb is no longer the one used.
- aws-terraform plans with the session switches off, so a stack apply runs only while Testing is down.
