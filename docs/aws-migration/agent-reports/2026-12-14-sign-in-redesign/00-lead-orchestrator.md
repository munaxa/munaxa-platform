# New light sign-in look for Munaxa ("Daylight split"), 14 Dec 2026

Thread: "Redesign the Munaxa sign-in page". Requested by Tamer.

## Summary

- **[V] Owner ask (09:31 UTC):** "Propose a new login, something new with a light background, show me." Then (09:44) "Also propose for 2fa".
- **[V] Three directions drawn** (English + Arabic, computer + phone, including the passkey button being built in the passkey thread): A Daylight split, B Soft glow card, C Clean paper. Sheets: [A](screens/A-sheet-v2.png), [B](screens/B-sheet.png), [C](screens/C-sheet.png), two-step [A](screens/A-2fa-sheet-v2.png).
- **[V] Owner picks:** A Daylight split (09:52) without the bottom "One Munaxa account for" app row; app two-step setup without a QR code on the phone itself (09:55, see below); "Approve" (09:56); the faint M watermark stays **on the right in both Arabic and English** (09:57).
- **[V] Built and merged:**
  - munaxa-identity#80, squash `dc7ebb3`: every Identity page (sign-in, two-step, password recovery, organisation choice, recovery codes) for Control, Docs, Work and School.
  - munaxa-work#167, squash `08b1941`: Work app sign-in screen (and the two-step code step on it).
  - munaxa-school#61: School apps (Teacher, Driver, Parent, Student) sign-in screen. See the status section.
- **[V] Look only.** No form field, route, cookie, token, script or permission changed, so no security review was needed. The Identity page Content-Security-Policy still allows exactly one stylesheet hash and `data:` images.
- **[V] Not deployed.** Testing stays off. The next Testing start picks up the new Identity image and new app builds.

## What changed

### Website (munaxa-identity `apps/api/src/ui/`)

- `layout.ts` frame: the page is now two halves. The brand side (`<aside class="side">`) has a pale wash of the product's colour, the product lockup (or the Munaxa Group mark), one line about the product, and a large faint Munaxa mark. The white form side (`.pane`) holds the language chip, the form without a card border, and the audit line.
- Lines per product, in English and Arabic: Work "Your people, pay and time in one place." School "Your school day, from the first bell to the last." Docs "Your documents, approved and in order." Control or no product "One account for every Munaxa app."
- The faint mark is a new CSS mask, `watermark.ts` (3.2 KB, the alpha of `@munaxa/platform` `assets/group/logos/symbol.png`). It is coloured by the palette and placed with a physical `right` so it stays on the right in Arabic (owner).
- Sign-in heading is "Welcome back" / "أهلًا بعودتك". The browser `<title>` stays "Sign in to Munaxa Work" and so on.
- Fields and buttons are 48 px with plain labels (no more uppercase monospace), and the focus ring uses the product's colour. The two-step emblem is now a tinted tile, and the code boxes are larger and line up with the form.
- On phones (960 px and below), the brand side becomes a short band above the form.
- The dark scheme still follows the device.
- Tests: `sign-in-page.test.ts` was updated (heading and title) and two tests were added: the brand side's content, and the mark on the right in Arabic. CI `verify` passed.

### Work app (munaxa-work `apps/mobile`)

- `sign_in_screen.dart`: a light header with the Work colour wash, the coloured Munaxa Work logo (new `munaxa_symbol.png` and `munaxa_work_wordmark.png` from `@munaxa/platform` `assets/work/logos`), "Welcome back", the app's line and the faint mark on the right. The form now sits on white below the header, instead of a card on the dark band.
- `brand.dart`: `MunaxaWorkLogo(onLight: true)` and `MunaxaWatermark`. The dark theme keeps the white artwork.
- Unused strings `signInTitle` and `signInBody` were removed.
- CI passed: mobile analyze and tests, the iPhone build, and the store pictures.

### School apps (munaxa-school `apps/mobile`)

- `login_screen.dart`: the same light header with the School colour (lockup `munaxa-logo-light.png`, or the dark one in the dark theme), the app's name, "Welcome back", the app's line, and the faint mark (`munaxa-symbol.png`, now listed in `pubspec.yaml`) on the right.
- New string `auth.welcome` in English and Arabic.
- The same PR adds pnpm overrides for two high advisories published after main last ran: `dompurify` >=3.5.0 (GHSA SAFE_FOR_TEMPLATES bypass) and `unzipper` >=0.12.5 (zip slip, used through exceljs). Without them `pnpm audit --audit-level high` failed. The lockfile was refreshed by a temporary workflow that then removed itself.

## Owner question answered: QR code on the phone (09:55)

Tamer asked how a person can add the QR code to their authenticator app when the code is shown on the same phone. They can't scan it, and the first mockup was wrong. The Work app's two-step setup already does this properly, and the new design keeps it:

1. **"Open in my authenticator app"** opens the `otpauth://` link, which adds the account directly in Microsoft or Google Authenticator on the same phone.
2. **"Or type this key"** shows the key with a Copy button.
3. The person types the 6-digit code from the app.

The QR code stays only on the website setup page, where it is scanned from the phone. Corrected screens: [A-app-2fa-setup-v3.png](screens/A-app-2fa-setup-v3.png).

## Screens

- Website, built (rendered from the merged code): [Work EN](screens/built-signin-work-en-d.png), [School AR](screens/built-signin-school-ar-d.png), [School AR phone](screens/built-signin-school-ar-m.png), [Work EN dark](screens/built-signin-work-en-dd.png), [two-step Work EN](screens/built-mfa-work-en-d.png), [two-step School AR](screens/built-mfa-school-ar-d.png), [Munaxa Group](screens/built-signin-group-en-d.png).
- Mockups and generators: project files `designs/2026-12-14-sign-in-redesign/`.

## Coordination

- **[V]** The passkey thread ("Add passkey sign-in to Munaxa", branch `claude/project-thread-48ou4d`) was told before and after the merge. It rebases on `dc7ebb3`, adds its passkey button and classes at the end of `STYLES`, and keeps its script hash unchanged.

## Status and open items

- **[V]** munaxa-identity#80 and munaxa-work#167 are merged.
- **[V]** munaxa-school#61 is merged (see the addendum below).
- **[O]** Nothing to do for the owner until the next Testing start. That start needs the new Identity image and new Work and School app builds (APK/.ipa). No migrations, no infrastructure change.
- **[U]** The app screens were not run on a device in this thread (no Flutter SDK in the session). CI ran their analyze and tests, and Work's store-picture job rendered the screens. Check them by eye at the next Testing start.

## Addendum: final state (10:2x UTC)

- **[V]** munaxa-school#61 squash-merged as `edcd366` after all checks passed (Flutter analyze and tests, JS/TS, Security scans, Images). The first run failed on a missing `assets/munaxa-symbol.png` entry in `pubspec.yaml` and on two new dependency advisories; both were fixed in the PR.
- **[V]** Merged: munaxa-identity#80 `dc7ebb3`, munaxa-work#167 `08b1941`, munaxa-school#61 `edcd366`.
- **[V]** The passkey work (munaxa-identity#79, `aff1e6b`) is merged on top of #80, so the passkey button sits in the new frame.
- Not deployed. Testing stays off until the owner says start.
