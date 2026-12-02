# Work demo company loaded in Testing (two-step sign-in for the demo loader)

Thread "Load Work demo data in Testing", 1 to 2 Dec 2026. Owner request (1 Dec 07:52 UTC): "i cant see
the demo data" in Munaxa Work. Result: the Work demo starter company (munaxa-work#80, `--dataset demo`)
is loaded into the Identity organisation `munaxa-group` (the one Testing company "Munaxa Test") on
2 Dec 2026 08:25 UTC: 434 records created, 1 already present, exit 0.

## Why it failed first

1. **401:** the loader's account holds `work-testing-org-admin`, which is in nonprod
   `MFA_PRIVILEGED_ROLES`, and Work refuses pay, payroll, contracts and documents to a session without
   `mfa`. A password alone only gets a challenge. No MFA rule was relaxed.
2. **403 `compensation.read`** (run 1, task c54d5201, 1 Dec): org-admin alone does not hold every grant
   the loader needs. Owner said yes (card, 11:15 UTC) to three more Testing personas on the loader
   account: `work-testing-hr-officer`, `work-testing-time-leave-officer`,
   `work-testing-payroll-preparer` (work-demo-account task, `bootstrap-account --role`). Together the
   four cover every loader route (computed route by route).
3. **No session** (run 2, task ddbbb4ee, 1 Dec): enrolment confirmed (200) but Identity opened no
   session because about 200 embedded Work grants did not fit in the 4 KB session cookie.

Nothing was written to Work in runs 1 and 2.

## Changes

| Change | Where | State |
| --- | --- | --- |
| Loader answers Identity's two-step challenge (`second-factor.mjs`): verify with a given key, or `--mfa-enroll` sets up a factor held in memory only (recovery codes dropped), `.test`-address guard, 401 renewal capped at 3 per run, `--dry-run-first` | munaxa-work#87, `851ef64` | Merged 1 Dec; independent review [2026-12-01-work-demo-loader-mfa-review](../2026-12-01-work-demo-loader-mfa-review/) (0 C/H, M-1/L-1/L-2/L-4 fixed) |
| Work api/admin pinned at testing-a01a663 (contains #87 and the #86 menu redesign) | platform#268 | Applied 1 Dec (run 46620300574) |
| `identity_token_product_grants` embed -> omit (Work reads grants by introspection); `identity_default_organisation = munaxa-group` | platform#272, `db6e69e` | Merged 1 Dec 13:09 UTC (owner card yes 12:08); applied in the combined apply run 46655751464 (identity rev 13), live from the 2 Dec start (identity rev 14) |
| Loader README: four personas, grants by introspection (it wrongly said org-admin suffices) | munaxa-work#95 | Docs-only PR |

## Run on 2 Dec 2026 (Testing up since about 07:50 UTC)

| Step | Evidence |
| --- | --- |
| Remove the orphaned factor: Identity `operator-cli mfa-reset --organisation munaxa-group --account-id c77f565f-9656-48b3-9eee-5b0e85b1871f --reference work-demo-loader-load-2dec` | dry run task 7a3fa783 ("enrolled=true; nothing changed"), apply task 394ce06b ("factor removed, 0 sessions, 0 refresh tokens revoked"); identity:14 command override, logs `/munaxa/nonprod/identity` |
| Load: `load-synthetic.mjs --dataset demo --mfa-enroll --dry-run-first` | task eb1011d7 on munaxa-nonprod-work-demo-loader:8, logs `/munaxa/nonprod/ops`: "Dry run: 401 to create, 1 already present, 33 not checkable without writing", then "Done: 434 created, 1 already present." exit 0; Work rate limit paused it twice |
| One-run secret `munaxa-nonprod/work-demo-loader/munaxa-group` (loader password) | DeleteSecret with 7-day recovery window, deletion 2026-12-09 08:26 UTC; its value was never read in a session |

## Notes for the next run

- After each run nobody holds the loader's factor (by design: no stored key). A later run needs
  `mfa-reset` first, then `--mfa-enroll` again, and a new one-run secret with the loader password.
- The demo dataset has fixed dates; load it before 13 Dec 2026 (review M-1).
- The owner's own account is not a demo employee, so the "My" self-service pages stay empty for him;
  the company screens show the demo data.
