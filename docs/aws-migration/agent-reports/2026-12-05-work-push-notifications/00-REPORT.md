# Munaxa Work app push notifications (5 Dec 2026)

**Owner ask** (Tamer, 5 Dec 2026 17:44 UTC, while testing the Work app): "the application should send
push notifications for waiting approvals or request, also when leaves approved or waiting for
approval received".
**Owner decision** (17:50 UTC, decision card): Firebase Cloud Messaging **directly** (not Amazon SNS
on top of Firebase, not an app that checks by itself).

## Result

Built, reviewed, not yet switched on. Push starts working after the owner's one-time Firebase setup
([01-OWNER-FIREBASE-SETUP.md](01-OWNER-FIREBASE-SETUP.md)) and the Testing switch-on that follows it.

| Change | Where | State |
| --- | --- | --- |
| Server, app, ADR-0089 | munaxa-work#113 (with the review fixes of munaxa-work#114) | see the PR |
| Testing switch (off by default), Firebase key custody script, this report | munaxa-platform (this PR) | see the PR |
| Security review | separate thread, report in its own folder | 0 Critical, 0 High, 0 Medium, 4 Low (fixed), 3 Info |

## Who is told what

| Event (leave or overtime/expense claim) | Line manager, when the step waiting is theirs | Employee |
| --- | --- | --- |
| Submitted | "waiting for your approval" | "received" |
| A step approved | "waiting for your approval" | "moved to the next approval" |
| Approved | | "approved" |
| Rejected | | "not approved" |

HR and company doctor steps are not pushed to: those steps name a role, not a person (same as the
existing emails). Text is English or Arabic by the app's language; "Munaxa" stays in Latin letters.
A push never carries a name, a date, a reason, an amount or a record id, because it shows on a lock
screen. Tapping it opens Team (an approval) or Leave (one's own request); one that arrives while
the app is open shows as a banner at the top.

## How it works

- Work API: table `push_device` (one row per phone and member, tenant row-level security);
  `PUT /api/v1/me/push-device` after sign-in and `POST /api/v1/me/push-device/forget` at sign-out.
  No route takes a member id: it is always the caller's own phone. Needs
  `identity.preference.manage`, which the employee and organisation administrator roles already
  hold (no Identity role change). At most 10 phones per member; a token Firebase reports as
  `UNREGISTERED` is deleted.
- Sender: FCM HTTP v1, signed in with a Google service account key (`FCM_SERVICE_ACCOUNT_JSON`),
  no Google SDK. `NOTIFICATIONS_PUSH_TRANSPORT` = `none` (default) / `log` (refused in production) /
  `fcm`. After the database commit, at most once, never blocks a decision; logs carry outcome and
  template only.
- Claims now raise `leave.claim.submitted|step-approved|approved|rejected` events (employment id and
  the step waiting only).
- App: `firebase_core` 5.2 and `firebase_messaging` 17.1. Firebase settings come from build values
  (repository variables `WORK_FIREBASE_*`), so an APK built without them has push off and works as
  before. Android 13+ asks permission once after sign-in.

## Testing switch-on (this PR)

- `infra/aws/stack/work-push.tf` and variable `work_push_notifications` (default `false`): when
  true, work-api gets `NOTIFICATIONS_PUSH_TRANSPORT=fcm` and reads `FCM_SERVICE_ACCOUNT_JSON` from
  `munaxa-nonprod/work-api`. Nothing changes in Testing until a later PR sets it.
- `scripts/aws/owner/work-fcm-secret.sh` (+ offline tests, run in CI): the owner adds the key to the
  work-api secret inside CloudShell, so it never passes through Claude or a chat. It refuses the
  default `firebase-adminsdk` account (review L-4), builds only on the pinned version `a027bba0`,
  carries every other key over unchanged, and overwrites and deletes the uploaded file afterwards.

## Checks run

- munaxa-work: `flutter analyze` clean, `flutter test` all pass (75 + 6 new push tests); Engineering
  Standards, Architecture, Localization, migration safety and dependency checks pass locally;
  TypeScript lint/typecheck/vitest in CI (see munaxa-work#113).
- munaxa-platform: `terraform fmt` clean; `test_work_fcm_secret.py` 12/12 pass locally. Terraform
  validate and tests run in CI (the registry is not reachable from this session).

## Owner setup done and push switched on in Testing settings (5 Dec 2026, later the same evening)

- 19:17 UTC: the owner created Firebase project `munaxa-work` with the Android app `com.munaxa.work`
  and sent the four app values from google-services.json (public client values, shipped in every
  APK). Repository variables cannot be set from a Claude session (the proxy refuses the Actions
  variables API), so they are committed in munaxa-work `apps/mobile/config/firebase_testing.json`
  and read by `mobile-testing-apk.yml` (munaxa-work#117); a `WORK_FIREBASE_*` variable still wins.
- 19:29 UTC: the owner ran `work-fcm-secret.sh add-key` in CloudShell with the key of the dedicated
  service account `munaxa-work-push`. Output (the only lines sent): `version_id work-api
  f3eaaee9-37a0-409e-833f-fbd81b03cab5 (AWSCURRENT; a027bba0 is AWSPREVIOUS)`, `changed_key
  FCM_SERVICE_ACCOUNT_JSON`. The key file was overwritten and deleted; Claude never saw the key.
- This PR: `secret_version_ids.work-api = f3eaaee9...`, `work_push_notifications = true` in
  `envs/nonprod.tfvars`, and the script's `EXPECTED_BASE` (and its test fixture) moved to f3eaaee9 so
  the next run is a `replace-key` rotation. Work images from 178e575 on (Publish run 5 Dec 19:15 UTC)
  carry the feature; `testing-deploy.yml` moves Testing to them. It takes effect at the next nonprod
  apply (owner Approve), and Testing stays off until the owner says start.

## Open items

1. Claude, when Testing is next started: test that Reem asks for leave and Yazan's phone gets
   "Leave request to approve" (new APK from munaxa-work#117).
3. Recommendations from the review, not built: L-1 (a person who learns another phone's token in the
   same company could take its pushes; text is generic) and I-3 (a session ended from another device
   keeps its phone registered until the app next opens).
4. iPhone: needs an Apple push key in Firebase when the iPhone app is built.
