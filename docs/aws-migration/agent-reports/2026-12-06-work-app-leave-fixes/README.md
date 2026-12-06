# Work app: leave submit fix, leave groups, camera documents, balances, clock choices, phone sign-in length

Date: 6 Dec 2026. Thread: "Fix leave submit and app asks" (owner phone test of APK 1.0.14 on Testing).

## Owner asks (6 Dec, all from Tamer)

1. Group the leave types in "Ask for leave"; Annual leave picked by default.
2. "Attach a document" can also take a photo with the camera.
3. Bug: submitting leave said "could not reach Munaxa Work, check your connection" while the phone was online.
4. Show the leave balance per type (other app's screenshots used for ideas only, nothing copied).
5. Clock map: choose what each punch is for (start or end work, break, hourly leave out and back, overtime start and end). Owner: "The map option is to know what the clock was for". Owner chose all 8 as live punches.
6. The app asked to sign in again after being idle.
7. One APK with all fixes.

## Causes found [R] (CloudWatch /munaxa/nonprod/work-api and /munaxa/nonprod/identity)

- Leave submit: the raise answer carries no `version`, so the app sent `expectedVersion: 0` and the API answered 400 (`@Min(1)`). The app mapped every non-2xx to "could not reach". Fixed: the app sends 1, takes back the draft if submission fails, and shows the server's reason for 400/409/422 and "something went wrong on our side" for 5xx. Only 408/429 and network errors say "check your connection".
- Idle sign-in: Identity refresh refused (`invalid-credentials`) about 15 minutes after sign-in. Phone sessions used the website idle window (15 min). Owner decision card 10:44 UTC: "8 hours idle, 30 days max" (the platform ceiling). Websites keep 15 minutes.

## Changes

- munaxa-work#120 MERGED `9e6f7c9`:
  - App: leave types in groups (days, hours), Annual by default; "Take a photo" and "Choose a file" for leave and claim documents (image_picker, JPEG, max 2400 px); tap a balance card for details (left now, left once waiting is approved, brought over, given, changed by HR, taken, lapsed, waiting; hours for hourly types); clock button opens 8 choices with the likely next one highlighted; breaks pause worked time; offline queue keeps the purpose.
  - API: `POST /api/v1/me/attendance` accepts `break_start`/`break_end` and an optional `purpose` (`work`, `hourly_leave`, `overtime`; only with clock in/out), stored in the event metadata. No migration. Own and HR views return the purpose; admin punches list shows a badge. OpenAPI updated.
- munaxa-identity#69 MERGED `fd866b4`: native (phone) sign-in sessions get 8 h idle and 30 days absolute, set after password sign-in, code exchange and each refresh. Integration test added.

## Tests

- `flutter analyze` clean, `flutter test` 88 passed, 1 skipped (local, Flutter 3.50.1). All CI green on both PRs (lint, typecheck, tests, standards, mobile, images).

## Delivery

- APK: https://github.com/munaxa/munaxa-work/releases/tag/work-mobile-testing-1.0.15 (from `9e6f7c9`).
- Testing deploy: dispatched 10:59 UTC (run 47641343866). Resolve chose Work 9e6f7c9 and Identity fd866b4; the deploy was refused by plan_guard on `aws_ecs_task_definition.identity_probe[0]: attribute volume changes` (nothing applied). Inferred cause: the AWS provider plans the volume's `configure_at_launch` unknown on replacement while state holds false (like `enable_fault_injection`). Fix proposed in munaxa-platform#367 (CI green, NOT merged: loosening the CD check waits for the owner's card). Owner finished testing 11:13 UTC; Testing shut down by the "Set up Work test employees and data" thread (run 47642721490). The fixes reach Testing at the next start: by a testing-deploy dispatch once #367 merges, or by the reviewed aws-terraform apply.

## Notes

- Two leftover draft leave requests from the owner's failed tries can be cancelled in the app.
- Leave balance design: ideas only from the owner's screenshots, no code, assets or wording copied.
