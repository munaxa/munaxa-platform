# Independent security review: Work app stays signed in until Sign out or reinstall

Date: 13 Dec 2026. Reviewer: independent review thread (read only; the feature was not rewritten).
Scope: munaxa-identity#77 head `f3d299d` and munaxa-work#156 head `305a13b` (both open, not merged, not deployed).
Owner ask (13 Dec): the Work phone app asks for the password only after Sign out or a reinstall; with the fingerprint lock on, it opens with the fingerprint.
Testing stays OFF; nothing deployed.

Labels: **[V]** verified in code, **[U]** not verified, **[R]** recommended, **[O]** owner decision.

## Result

**0 Critical, 0 High, 2 Medium, 3 Low, 6 Info.**

The change itself is narrow and correct: only sessions held by a registered native client get the long life, refresh-token rotation and reuse detection are untouched, and every server-side revocation that existed before still ends a phone session. Both Mediums are **pre-existing gaps** that were bounded by the old 30-day limit and now last up to 10 years. They apply whichever answer the owner gives on the open card (no time limit vs 90 days unused); 90 days unused would shorten them, not close them.

## What was checked and holds [V]

| Area | Evidence |
| --- | --- |
| Rotation and reuse detection unchanged | `keepForPhone` only extends the refresh token with `rotatedAt: null, revokedAt: null, expiresAt > now` (native-sign-in.service.ts ~736). The single-use claim is still the compare-and-swap `markRotated` (refresh-token-store.adapter.ts); a used token stays used and its replay revokes the family (platform auth/src/tokens.ts 329, 370). New integration test replays the spent token after 40 days and gets 400. |
| Every refresh re-checks the account | `AuthService.attemptRefresh` (auth.service.ts 778-870): account must be `active` with the current `tokenVersion` (password change, reset, MFA reset, disable bump it), session re-validated, `touch` refuses a revoked row. A 10-year refresh token cannot outlive any of these. |
| Websites stay 15 min / 12 h | `keepForPhone` is called only from the native service: password sign-in (544), code redeem after `bind` (660), and refresh after `boundTo` (693). Browser `/auth/refresh` never calls it; `DEFAULT_SESSION_POLICY` stays 15 min idle / 12 h. A browser refresh token presented to the native endpoint is still refused and signed out (S2-10). |
| Access tokens stay short | `answer()` uses the ordinary access-token `exp`; only the session row and the live refresh token are extended. |
| Ceiling bypass is scoped | `SESSION_POLICY_CEILING` (8 h / 30 d) still caps every policy-made session; the 10 years is written only on rows a bound native client holds. |
| Fail-closed on error | `auth.refresh` slides the session to 15 min before `keepForPhone`; if `keepForPhone` fails the phone session ends in 15 min rather than living long. |
| Token storage | Refresh token and organisation in `flutter_secure_storage`: iOS Keychain `first_unlock_this_device` (not synced, not in backups, not moved to a new phone); Android Keystore-backed with `resetOnError`; `android:allowBackup="false"`. Access token in memory only. |
| Reinstall wipe | `shared_preferences` (NSUserDefaults) is deleted with the app on iPhone while the Keychain survives, so a missing marker means a fresh install and `deleteAll()` runs before `SessionController` reads. "Offload app" keeps both, so it stays signed in (correct). Android skipped on purpose (Keystore entries go with the app). |
| Fingerprint lock | `local_auth` with `biometricOnly: true`; `locked` starts true when the lock is on; the lock screen replaces the whole UI and an app-switcher cover hides content; the lock preference lives in the Keychain/Keystore and is cleared on sign-out. |

## Findings

### M-1 Medium: "Forgot password" ends sessions only in the home organisation [V]

`PasswordRecovery` gets `homes` without `memberships` and its `revokeCredentials` calls `revokeAllForUser(tenantId, userId, 'password-reset')` for one tenant only (identity apps/api/src/platform/security.ts ~312, password/password-recovery.ts 89-91, 905, 1110). Password **change** loops over every membership (password-change.ts 202-209) and so does MFA reset (mfa-flow.service.ts 516, 535), but reset does not. Under ADR-0010 a person signed in on the phone to an organisation that is a membership, not their home, keeps that session after a reset, because the membership account's `tokenVersion` is not bumped. Reset is exactly what someone does after losing a phone or suspecting a leaked password. Before #77 that session died within 30 days; now it lives up to 10 years.

[R] In `revokeCredentials`, also revoke every membership's sessions (same loop as password change), inside the same unit of work. Add an integration test: phone session in a membership org, reset at home, refresh refused.

### M-2 Medium: an organisation cannot end a leaver's sign-in once it has been used [V]

Work's "withdraw login" calls Identity `DELETE …/accounts/:id/invitation`, which refuses an account already used (`account-in-use`, organisation-accounts.service.ts 434-441). No org-admin route disables an account or signs a member out of all devices; `CredentialRevocation.disable` is reachable only from the operator CLI (ops/operator.ts 302). Work's own-employment lookup (people/own-employment.ts) does not check whether the job has ended. HR can remove roles, but the phone session itself stays live. With the old limit a leaver's phone was signed out within 30 days; now it can stay signed in for years. [U] What a leaver can still read depends on which roles remain; not traced in this review.

[R] [O] Give HR / org admin "End this person's sign-in" (disable the account in this organisation and revoke its sessions), or end sessions automatically when the Work membership or the last job ends. This is a new feature, so it needs the owner's yes.

### L-1 Low: Sign out while offline (or without an access token) leaves the server session alive [V]

The app forgets its tokens first, then calls `/api/auth/native/revoke` best effort (session.dart 220-229, identity_client.dart 307-320). Identity's `logout` takes the tenant from the access token, so with no access token nothing is revoked, not even the refresh token (auth.service.ts logout). The app's comment says the session "ends at Identity when its refresh token expires", which is now 10 years. The token is gone from the phone, so the risk is an orphaned live session in the device list, not access.

[R] Let revoke work from the refresh token plus `organization` alone; have the app keep a pending revoke and retry it on next launch; update the stale comment.

### L-2 Low: the iPhone reinstall wipe is local only [V]

`forgetEarlierInstall` deletes the Keychain but does not tell Identity, so the previous install's session stays live for 10 years, appears in the device list, and counts toward the 10-session limit (oldest evicted first, so it does no functional harm).

[R] Before `deleteAll()`, read the stored refresh token and organisation and send the same best-effort revoke.

### L-3 Low: the fingerprint lock is a screen, not a key [V]

The refresh token is not stored behind biometric access control, and `session.restore()` refreshes and loads the profile before the lock is passed (app_state.dart 197-206). On an unmodified phone this is fine (the Keychain/Keystore and the app sandbox protect it). On a rooted or jailbroken phone in someone else's hands the screen can be skipped. A 10-year session raises the value of such a phone.

[R] Optional: when the lock is on, write the refresh token with biometric-bound access (iOS `biometryCurrentSet`, Android `setUserAuthenticationRequired`) and load nothing until unlocked; keep today's storage when the lock is off.

## Info

- I-1 First launch after updating to work#156 on iPhone has no marker yet, so every existing iPhone install is signed out once. Functional, one time; worth a line in the release note.
- I-2 `forgetEarlierInstall` fails open if preferences cannot be read, and `forgetEverything` swallows a Keychain error before the marker is set (a failed wipe is then never retried). Deliberate trade-off; acceptable.
- I-3 A lost refresh response followed by a retry is treated as reuse and signs the phone out (no grace window). This remains the one way the owner may still see the password screen; it is the safe behaviour.
- I-4 Rotated refresh-token rows keep their original 30-day expiry and can be removed by `deleteExpired`; a replay after that is answered "unknown" instead of "reuse" (no family revoke). Not exploitable: the replayed token gives nothing.
- I-5 The native client is public (PKCE, no secret), so anyone who has the password can call `/api/auth/native/password` from a script and receive a 10-year session. It needs the password and is ended by a password change or the device list. Accepted by design.
- I-6 With the fingerprint lock off (the default) the phone's own screen lock is the only gate for as long as the app stays installed. This is the owner's choice; the app could suggest turning the lock on.

## Not covered

CI on both PRs was still running at review time. Integration tests were not re-run locally (they need PostgreSQL); the reading relies on the code and the new tests in the PR. Neither PR was merged by the reviewer.
