# Two-step is the person's choice; company sign-in and password reset in the apps

Date: 1 Dec 2026. Requested by Tamer (20:46 UTC): "Mfa should be optional and can be enabled by the
user himself, also on mobile application, when press on login with microsoft it should write the
email inside the application then open a browser for the password. Also when press on forget the
password the reset should be inside the application not a browser."

Owner decision (decision card, 21:11 UTC): **optional for customers only**. Munaxa staff on the
Control console still need two-step.

Labels: **[V]** verified, **[E]** estimated, **[R]** recommended, **[U]** unverified, **[O]** owner
action required.

## Outcome

| Repository | PR | What |
| --- | --- | --- |
| munaxa-identity | #61 | ADR-0014. Two-step no longer forced on customer roles (only `MFA_PRIVILEGED_ROLES`, which now lists Control staff only). Native account routes for the apps: two-step status, turn on (secret + `otpauth` link), confirm, new recovery codes, turn off (password and a code, fresh confirmation). Password reset in the app: an 8-digit emailed code, exchanged for a one-time Platform reset token, then the new password. Authorize (native and web) takes `login_hint` + `sign_in=company` and sends the person straight to their company's Microsoft or Google page. |
| munaxa-work | #93 | API: `WORK_SENSITIVE_PERMISSIONS_MFA` defaults to off (ADR-0081 amended). App: "Sign in with Microsoft or Google" asks for the work email first and passes it to the browser; "Forgot your password?" and "Two-step sign-in" (Me tab) are app screens. |
| munaxa-school | #52 | API: the second factor is required only for Munaxa platform roles, no longer for school administrators. Company sign-in passes `login_hint` and `lang`. Teacher and driver apps: the same email-first company sign-in, forgot-password screens and two-step screen. Dependency overrides for advisories published today (websocket-driver, ws). |
| munaxa-docs | #200 | Federation no longer asks tenant administrators for a second factor (`MFA_REQUIRED_ROLES` removed). Docs has no Munaxa-staff role, so no staff role loses its check. |
| munaxa-platform | #291 | `mfa_privileged_roles` keeps only `control-operator-admin` and `control-operator-viewer` (nonprod and prod); the "production Work needs Identity MFA" validation is removed; Stage E task expectations follow. Also carries this report. |

[V] Tests: Identity 42 files / 673 tests, Work API and mobile (46 widget/unit tests), School 18 e2e +
40 unit + 51 Flutter tests, Docs typecheck (13 packages) and 149 unit tests, platform
`test_task_guard.py` 65 tests. CI on each PR is the final check.

## Security trade-off (please read)

- **Customers can now hold payroll, HR, pay and personal-data permissions with only a password.**
  Before, Work refused those features to a session without a second factor, and School and Docs
  required it of administrators. A stolen or reused password is now enough for those accounts unless
  the person turns two-step on. Mitigations that stay: account lockout and sign-in rate limits, and
  anyone can turn two-step on in the web or the apps.
- **Munaxa staff keep it.** Control operator roles stay in `MFA_PRIVILEGED_ROLES`; School still
  requires it for platform roles; the Control Terraform validation stays.
- [R] Before real customers, consider letting each organisation's administrator require two-step
  for their own members (a per-organisation setting). Not built; this is a note, not a change.
- The password reset code is 8 digits, stored only as an HMAC, 5 tries, then the person starts
  again; requests have a per-address and a per-account budget, and the answers are the same whether
  or not the address exists.

## Independent security reviews

File [01-security-review.md](01-security-review.md). Summary: Identity #61 and Work #93 had 0
Critical/High, 1 Medium (fixed) and 4 Lows (3 fixed, 1 accepted). School #52 and Docs #200 had 0
Critical/High/Medium and 4 Lows (3 fixed, 1 accepted).

## Not deployed

[V] Nothing was applied to AWS or Testing. Merging publishes `testing-*` images as usual, but the
Testing stack runs them only after a pin change and apply. **[O] Tamer's yes is needed** before
Testing gets: the Identity, Work, School and Docs pins from the merged commits, and platform #291
applied (it changes Identity's `MFA_PRIVILEGED_ROLES`). Each app origin that uses company sign-in
must have its Microsoft and Google callback registered, as today.

New Testing APKs for the Work app and the School apps are built from main by their own workflows.
