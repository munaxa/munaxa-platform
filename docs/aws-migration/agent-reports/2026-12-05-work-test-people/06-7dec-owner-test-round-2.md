# 06 - 7 Dec 2026, owner test round 2 and shutdown

Thread "Fix Work issues from today's test". Testing was up from 11:55 UTC. The owner tested from about 12:15 UTC and said "Stop testing for today" at 13:14 UTC.

## What the owner found, and what was done

| Finding (owner's words, shortened) | Cause | Fix |
|---|---|---|
| "Give leave days" adds to the balance (17 + 14 = 31); it should set the number | The form granted an entitlement | work#125: **Set leave days** shows the days the person has and posts the difference as an adjustment (`set-by-hr`) |
| Reem shows -3 days and cannot ask for leave | The -3 card is her **2027** leave year (5-7 Jan leave approved before the balance check). The app showed every year's card unlabelled and checked requests against the first one | work#125: the app shows the current year's card and checks a request against the year it falls in |
| Error on adding an approver stand-in (`identity.rejection.cover_needs_login`) | Stand-ins must be a job linked to a login; the list offered everyone, and the refusal key had no words | work#125: the list shows only jobs held by a login (new Identity query `approval-covers/candidates` in the Work API); refusal keys resolve to words |
| Sick leave approved at once, but a notification asked the manager to approve | The demo sick rule had `approvalsRequired 0` (by design of the demo data); the push still went out | Testing data: demo-sick-policy approval steps set to **manager then HR** (loader run, 201). work#125: no push for a request that needs no approval |
| Notification rings only when the screen is turned on | No notification channel: Android filed pushes under "Miscellaneous" (does not alert). Server already sends priority HIGH | work#126: "Approvals and requests" channel, IMPORTANCE_HIGH, default for Firebase |
| Must refresh the app to see the request to approve | Lists loaded only on open or pull | work#126: open lists reload when a push arrives, is tapped, or the app returns after 10 s |
| App update asks for the password again | Identity kept the S2-10 "which app holds this session" binding only in its cache; Testing's cache is a Valkey sidecar with no persistence, so every Identity restart refused every phone (`REFRESH_OTHER_CLIENT` at 11:34 and 12:00 UTC) | identity#72: binding also stored on the session row (`attributes.nativeClient`), cache refilled from it. Phones sign in once more after the next start, then stay signed in |
| Admin website timed out | Not the keep-alive: it renewed every 2 min 12:16-12:38 UTC. 17 minutes without activity then `idle-expired` (Identity DB) under the 15 minute website limit | **Owner decision 13:11 UTC: websites 1 hour idle.** platform#377 (`identity_session_idle_timeout = "1h"`), applied at the next start |
| IDs shown instead of names on the website | Several screens print `user:<id>` or job ids raw | work#126: the admin shell names every such identifier ("Name (EMP-...)", id kept as tooltip) through a server action reading as the signed-in person |
| Leave pages: bar should be buttons that show one part, not a long scroll; Leave setup awkward | "On this page" was scroll links; Leave setup listed one entry per leave type form | work#126: on /leave pages the bar is a row of buttons showing one section at a time; form headings inside a section are no longer entries |

## Merged

- munaxa-work#125 `76c217e`, #126 `c125025`
- munaxa-identity#72 `e3bc16e`
- munaxa-platform#377 (websites 1 hour), merged while Testing was down; its apply waits for the owner's Approve at the next start

## Shutdown

aws-session down run 47828467514 (dispatched 13:15 UTC). testing-deploy dispatched while down so the next up runs Work `c125025` and Identity `e3bc16e`. Loader secret back in scheduled deletion (6 Jan 2027).

## Next start

1. nonprod apply for platform#377 (owner Approve; intent: 1 Identity task definition replaced).
2. Arm and up as usual; migrations (none new today); seed-work-roles not needed (no role change).
3. Phone app: the APK built from `c125025` (1.0.18 or later). Sign in once after installing.

## Evidence

Identity logs `/munaxa/nonprod/identity` (refresh 401 at 12:56:04 UTC; `native.token.refused REFRESH_OTHER_CLIENT`); read-only session query via RunTask of identity:20 (revocation reasons: `idle-expired` x14, `risk-detected` x10 for the loader account's own runs).
