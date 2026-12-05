# Independent security review: Munaxa Work push notifications (munaxa-work#113, ADR-0089)

- **Date:** 5 Dec 2026
- **Asked by:** project coordinator, after the owner's request (5 Dec, 17:44 UTC) for push notifications on waiting approvals and on leave/claim progress, and the owner's choice of Firebase Cloud Messaging directly.
- **Reviewed:** munaxa-work#113 at `7a1dc27` (branch `claude/project-thread-b4fecm`), 40 files.
- **Fixes:** munaxa-work#114 (`5e2fae8`), opened into #113's branch so both land together.
- **Nothing deployed, no AWS or Firebase change.** Labels: [V] verified in code, [R] recommended, [O] owner action.

## Result

**0 Critical, 0 High, 0 Medium, 4 Low, 3 Info.** L-2, L-3, L-4, I-1 and I-2 fixed in #114. L-1, I-3 left as recommendations; both only matter for text that already carries nothing personal.

## What holds [V]

| Area | Finding |
| --- | --- |
| Token ownership | `PUT /api/v1/me/push-device` and `POST .../forget` take no membership or user id; the owner is the authenticated membership the tenant middleware resolved, and `identity.preference.manage` is checked. Forget deletes only `(tenant, own membership, token)`. No route ever returns a token. |
| Tenant isolation | `push_device` is under `app_protect_table` (standard RLS) and every statement also filters `tenant_id`. Unique key is `(tenant_id, token)`, so one phone in two companies is two separate rows. Sending runs in the event's tenant context. |
| Who is pushed | Targets are the active, non-deleted memberships of the job's holders (`identity.active-memberships-for-employment`), so a leaver or suspended member gets nothing. Manager push only when the step now waiting is `line_manager`; HR and company-doctor steps are not pushed. |
| Lock-screen text | 10 templates x 2 languages: no name, date, reason, leave type, amount, note or record id; tapping opens Team or Leave only (`data.screen`). Sick leave reads as "leave". "Munaxa" never translated. Claim events carry only `employmentId` and the waiting step. |
| Secret handling | `FCM_SERVICE_ACCOUNT_JSON` only from the environment (task secret), validated at boot; config errors print the variable name, not its value; logs carry outcome, template and correlation only (never token, person or text). JWT signed locally (RS256, 1 h), access token kept in memory only, dropped on 401. `log` transport refused in production. |
| Input | Token 32-4096 chars, `[A-Za-z0-9_:.-]`, platform and language from fixed lists; 10 phones per member, oldest dropped. |
| App | Firebase settings come from `--dart-define` repository variables (not secrets, they ship in the APK anyway); without them push is off. Sign-out tells the server to forget, then `deleteToken()`; any session end (revoked, expired) deletes the Firebase token, so later sends get UNREGISTERED and the row is dropped. Push registers only when the profile holds `identity.preference.manage`. |

## Findings

| Id | Severity | Finding | Status |
| --- | --- | --- | --- |
| L-1 | Low | **Same-company token takeover.** Registration is "newest wins" per `(tenant, token)`. A member who learns a colleague's FCM token (from their phone, not from the API) can register it as theirs: the colleague stops receiving pushes and gets the attacker's generic ones. Needs the device token; no data is exposed. | [R] Accept; or keep newest-wins only when the same installation proves it (e.g. an installation id stored in the app's secure storage). |
| L-2 | Low | **Any 404 deleted the phone.** A 404 without `UNREGISTERED` (for example a wrong project id in the key) would have deleted every member's token on the first sends. | Fixed in #114: only `errorCode`/`status` `UNREGISTERED` forgets; test added. |
| L-3 | Low | **Serial sends on the request path.** Event handlers are awaited after commit; each phone could take up to 10 s, one after another, delaying the submit or approve answer. | Fixed in #114: a person's phones are sent to in parallel. |
| L-4 | Low | **Service account scope not stated.** The owner steps said "service-account key" only; Firebase's default `firebase-adminsdk` account can manage the project's other Firebase services. | Fixed in #114 (ADR-0089): dedicated account with only `roles/firebasecloudmessaging.admin`, key only in AWS Secrets Manager, rotation steps. [O] when creating the key. |
| I-1 | Info | Boot accepted a key the transport then refused (no `PRIVATE KEY`), turning push off silently. | Fixed in #114; test added. |
| I-2 | Info | The app's Firebase API key is public inside every APK. | ADR note in #114: restrict it to `com.munaxa.work` + signing fingerprints and the Firebase APIs used. [O] |
| I-3 | Info | A session revoked from elsewhere (lost phone, password reset) keeps the server row until the app next runs and deletes its token; that phone still gets generic pushes meanwhile. | [R] Forget push rows of a membership when Identity revokes its sessions, in a later change. |

## Checks run

- Read every server, migration, config, workflow and Flutter file in the diff; traced `deliveriesFor`, `holdersOf`, `pushTargetsIn`, the in-process dispatcher and the tenant middleware.
- TypeScript and vitest for #114 run in CI: local install needs the GitHub Packages token (same as the author noted).

## Links

- munaxa-work#113: https://github.com/munaxa/munaxa-work/pull/113
- munaxa-work#114 (fixes): https://github.com/munaxa/munaxa-work/pull/114
