# Security review: Work app Home, leave month by month, attendance by period (munaxa-work#181)

- Reviewed: munaxa-work PR #181, branch `claude/project-thread-niw3it`, head `7d77b10` (commits `11c404d`, `7d77b10`), against `main`.
- Reviewer: independent Claude thread "Review app fixes security", 16 Dec 2026. Read-only review; nothing pushed to the PR branch; the reviewer does not merge #181 (owner OK pending in the builder thread).
- Owner asks behind the change (16 Dec 2026): Home card scroll stops under the finger; profile picture becomes a "You" tab with the employee photo; annual leave shows the balance at year end and what each month adds; My attendance by a chosen period; My requests and My overtime show the last 4 with "Show more".

## Result

**0 Critical, 0 High, 0 Medium, 0 Low, 4 Info. Nothing to fix before merge.** [V]

## What changed that matters for security

| Area | Change | Verdict |
| --- | --- | --- |
| Server, leave | `LeaveBalanceView.earnedByMonth` added (contract `views.ts`), filled in `balance-queries.ts` `withEarning` from new pure function `domain/yearly-days.ts` `earningByMonth` | Read-only, no new route, permission, query or DB read |
| Server, attendance | None. The app reads the existing `GET /v1/me/attendance` with `from`/`to` | Server limits unchanged |
| App (Flutter) | You tab (`shell.dart`, `MeScreen`), period chips and range picker (`attendance_screen.dart`), month-by-month card (`balance_sheet.dart`), first-four list (`leave_screen.dart`), Home hit-test (`home_screen.dart`, `time_card.dart`) | No change to sign-in, tokens, storage, HTTP client or URLs |

## Checks

1. **No other person's data in `earnedByMonth`.** [V] `withEarning` adds the field to the same balance row it already returns, computed only from that row (`accruedMinutes`, `leaveYearStart`, `leaveYearEnd`) and the employment start date it already read for `notYetEarned`. Both callers keep their existing gates: `leave.balances` needs `leave.balance.read` (held only by `work-hr-admin`, `work-hr-officer`, `work-payroll-admin` in identity `artifacts/work-roles.json`), and `leave.my-balances` (`/v1/me/leave/balances`) needs `leave.read-own` and pins `employmentId` to the caller's own employment from `audienceOf(...).ownEmployment()`. No query parameter was added.
2. **No new authorization path.** [V] No controller, command, query name, permission or role changed. `earningByMonth` is pure (no I/O).
3. **Size bounded.** [V] `earningByMonth` returns at most 24 entries (`total > 24` returns empty) and nothing for rules without yearly service bands or with no accrued days; balances pages are capped at 200 rows (`MAX_PAGE`). No new DB reads per row.
4. **Same rule as what can be taken.** [V] Each month equals the grant minus `notYetEarned` on that month's first day (asserted in `leave-yearly-days.test.ts`), so the screen cannot promise more than the request check allows.
5. **Attendance range reads.** [V] Server `ownRange` (`self-service-views.ts`) still caps each read at 31 days (`MAX_OWN_RANGE_DAYS`), returns only today when `from > to`, ignores malformed dates (`civilDate` in `my-attendance.controller.ts`), and the controller accepts no employment: whose days they are comes from the sign-in's own primary employment, re-checked after the store read. The app's 92-day period becomes at most 3 parallel 31-day reads of the caller's own days; the global per-person API rate limit applies. No way to name another employee.
6. **App auth and tokens.** [V] The diff touches no token storage, refresh, sign-out or API client code. Every new read (including each part of a multi-part attendance read) goes through `app.api.get` and handles `ApiSignedOut` with `app.signOut()`. The You tab shows `OwnAvatar` from the already loaded own profile photo (no new network call). The removed top-right picture panel is replaced by the full `MeScreen`, which keeps Sign out, passkeys and devices.
7. **Home scroll fix.** [V] Hit-test change only (`HitTestBehavior.opaque` plus a small render box choosing the scroll or the time card); no action fires on a scroll-stopping touch beyond what the card already did.

## Info (no action needed)

- **I-1 Start month visible in `earnedByMonth`.** For someone who joined during the leave year the list starts at their start month. Only HR/payroll roles (who already read employment start dates) and the person themselves can read it, and it was already derivable from `notYetEarnedMinutes`. Accept.
- **I-2 Period limits are app-side.** The 92-day longest period and 1-year look-back are enforced in the app only; the server allows any 31-day window of one's own history, as before this PR. Own data only, so no server limit is needed; noted so nobody relies on the app limit.
- **I-3 Past and future years.** `earnedByMonth` is also given for other leave years' rows (it does not depend on today). Same numbers as the row already shows; harmless.
- **I-4 CI at `7d77b10`.** "Images (api, migrate, admin)" and "Lint · Typecheck · Test · Build" failed on Docker Hub `429 Too Many Requests` pulling `moby/buildkit` (runner infrastructure, not this code); Mobile and iPhone jobs were still running at review time. A re-run is needed before merge; the leave unit tests could not be run locally (private package install), so they rest on CI.

## Not reviewed

- Visual and usability checks of the new screens (builder thread and owner).
- Behaviour on a real phone (Testing is off; needs the next APK / iPhone build).
