# Work app stays signed in until Sign out or reinstall (13 Dec 2026)

Owner (Tamer, 13 Dec 2026): "For the Work app I don't want to enter username and password again unless
the app was removed then installed, or I clicked Sign out. It should always open, or if I use the
fingerprint, always log in with the fingerprint." Later: "This for iOS and Android."

## Owner decisions

- **No time limit** (decision card, 13 Dec 06:15 UTC), not "90 days unused". [V]
- **Yes, add it for HR** (decision card, 13 Dec 06:15 UTC): the company can end a leaver's sign-in,
  because phones now stay signed in for years (security review M-2). [V]

## What changed

### munaxa-identity#77 (MERGED `81ae0b7`)

- A session held by a phone app now lasts **ten years** without use and from sign-in, which is no
  practical limit. Before this (6 Dec) it was 8 hours without use and 30 days from sign-in. The
  session's live refresh token gets the same deadline; before, it expired 30 days after it was issued.
  Browser sessions are unchanged (15 minutes idle, 12 hours). [V]
- Still ends the phone's session at once: Sign out, "sign out everywhere" or the device list, a
  password change or reset, an MFA reset, a disabled account, and a refresh token that was already
  used being presented again (reuse detection). [V]
- Review M-1: a forgotten-password reset now ends sessions in **every** organisation the person
  belongs to, as a password change already did. [V]
- Review L-1: native revoke accepts `refresh_token` + `organization` (no access token), so a Sign out
  after an app restart ends the session at Identity too. [V]
- Review M-2 (owner pick): `POST/DELETE /api/auth/organisation/products/:product/accounts/:accountId/sign-in-block`.
  The product's administrator, or HR (employee-login scope), and HR only for employee-only logins.
  Blocking disables the account in this organisation and ends every session, refresh token, reset
  link and setup code. Never one's own account, a privileged account, another product's login, or a
  home credential another organisation uses. Unblocking lifts only a block that this route made.
  Review L-4: a later staff or automatic disable is never lifted. [V]

### munaxa-work#156 (MERGED `5827a0a`; Android and iPhone app, admin website, API)

- iPhone keeps Keychain entries after the app is removed, so a reinstalled app would open signed in.
  On the first run of an iPhone install, the app now forgets what an earlier install left there and
  signs that session out at Identity (review L-2). Android already deletes it with the app. [V]
- Sign out sends the organisation with the refresh token. If the phone is offline, the sign-out is
  kept and finished at the next launch (review L-1). [V]
- Admin website: the member's Sign-in section has **End sign-in** and, once ended, **Let them sign in
  again** (English and Arabic). API: `POST/DELETE /api/v1/identity/members/:membershipId/sign-in-block`
  (`identity.employee-login.manage`). [V]
- The fingerprint or face lock is unchanged: with it on, opening the app asks only for the
  fingerprint. "Sign in with my password instead" signs out. [V]

## Security review

Independent review: [2026-12-13-work-stay-signed-in-security-review/](../2026-12-13-work-stay-signed-in-security-review/).
The first pass found 0 Critical, 0 High, 2 Medium and 3 Low. M-1, M-2, L-1, L-2 and L-4 are fixed.

Still open:
- **L-3 (optional):** the fingerprint lock is a screen, not a key.
- **L-5:** a person whose sign-in another company also uses cannot be blocked by one company.
  Munaxa support can disable it.

## Things to know [O]

- **Trade-off:** someone with an unlocked phone where the app is open stays signed in. They stay
  signed in until the phone is signed out from the device list, HR ends the sign-in, or the password
  is changed. The phone's screen lock and the app's fingerprint lock are the protection.
- iPhone testers already on the sideloaded app are signed out **once** when they install the new
  version.
- **Not deployed;** Testing stays off. At the next Testing start:
  - Identity at or after `81ae0b7`, and Work at or after `5827a0a`;
  - a new APK and `.ipa` (built automatically from main);
  - no migration and no role reseed.
