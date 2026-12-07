# 03: 6 Dec start, manager web 404, web pages for /team and /me

Thread "Set up Work test employees and data", 6 Dec 2026. Times are UTC (Amman is UTC+3).

## Start (owner "Start", 08:29)

- Nonprod apply run 47628143084 (owner Approve, 2 task definitions replaced, matched the intent of #363).
- Testing deploy: Work at a651c91. H-20 armed (P 14:30, S 15:00). Up run 47629594317.
- Migrations by hand for all five products (all exit 0). The aws-session migrate job is skipped on dispatch.
- Loader: an MFA reset, then `ONLY=leave-types`. That made 13 leave types (annual and sick already existed). The loader secret is back in scheduled deletion (5 Jan 2027).
- Work app APK 1.0.14 sent.

## Manager web 404 (owner report 09:35)

**Cause.**
- The Work admin home sends a manager with no admin screens to `/team`.
- The manager portal (`/team`) and the employee portal (`/me`) exist in munaxa-work (#66), but they were never published or deployed. Their ECR repositories, publish matrix entries and image pins were all missing.
- So `/team` fell through to the admin catch-all (listener rule 52), which shows the Next.js 404.

**Fix.**

| Change | What | State |
|---|---|---|
| munaxa-work#119 | publish-images-testing / -ecr build and push `munaxa-work/employee-portal` and `munaxa-work/manager-portal` | merged 8d4fbe9; publish run 47645807257 pushed both images |
| munaxa-platform#365 | CD pins and resolver know the two keys; `pins.py fill` takes a key that is new or empty from tfvars; bootstrap ECR list + CD PassRole for the two execution roles | merged 4d6a8ca |
| munaxa-platform#366 | CD resolver leaves out images Testing does not run yet (empty pin). Without it, #365 made every Work deploy fail, because the repositories did not exist yet | merged 03c25cd |
| munaxa-platform#369 | pins both portal images (8d4fbe9); nonprod intent of 23 changes; bootstrap import blocks for the two repositories | open: **merge at the next start, just before the apply** |

**AWS, through the root connector, with the owner's OK on decision cards (11:08 and 11:10):**
- Created the ECR repositories `munaxa-work/employee-portal` and `munaxa-work/manager-portal`. They are IMMUTABLE, scan on push, AES256, with the bootstrap tags and the same lifecycle policy as `munaxa-work/admin`.
- `munaxa-work-image-publisher` inline policy `push-own-images`: added only these two repository ARNs.
- `munaxa-shared-deployer-nonprod-cd` policy v2: PassRole for `munaxa-nonprod-work-employee-portal-execution` and `munaxa-nonprod-work-manager-portal-execution`, as #365 declares.
- All three now match Terraform on main. The repositories are adopted by import at the next bootstrap apply.

## Shutdown (owner 11:13, "you can stop testing, I am finished")

- Down run 47642721490 succeeded.
- The portals were not put live today. Owner first chose "today", then ended testing.

## Next start

1. Merge platform#369.
2. Dispatch the aws-terraform nonprod apply. The owner approves the plan.
   - The intent was written from the code, not from a plan. If the plan differs, the check prints the differences; fix the declaration and run it again.
3. Arm H-20, then up.
4. Run migrations by hand.
5. Check the target health of both portals, then sign in as Yazan (`EMP-2021-000004`) on the web. `/team` should open.
