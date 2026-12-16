# Two-step code: six rounded gray boxes with a dash in the middle (16 Dec 2026)

**Owner ask (Tamer, 16 Dec 2026 07:43 UTC, while testing):** "In 2fa login page keep the 6 boxes rounded gray and put dash - in the middle", then (07:44) "Dont round them with color when start typing".

## Result

| Surface | PR | Merged | On Testing |
| --- | --- | --- | --- |
| Munaxa sign-in website (Identity): sign-in code page, two-step setup page, Recovery codes page | munaxa/munaxa-identity#82 | `a8e5c29` | **[V] Yes**, Testing deploy run 49749903372 moved identity `7d090d1 -> a8e5c29`, finished 08:13 UTC (10:13 Amman) |
| Work phone app sign-in (two-step step) | munaxa/munaxa-work#177 | `87b3f5d` | **[V] Yes**: Android pre-release `work-mobile-testing-1.0.46` and iPhone `work-mobile-iphone-testing-1.0.73` (both built from `87b3f5d`); install the new app |
| School Teacher/Driver apps sign-in (two-step step) | munaxa/munaxa-school#63 | `2710400` | In the code only; School apps have no Testing download build |

## What changed [V]

- The code shows as **3 boxes, a dash, 3 boxes**. Boxes are rounded and filled light gray (dark gray in dark mode), with no border.
- **No coloured ring** when the field gets focus or typing starts. The only "you are here" cue is a thin caret, in the text colour, in the next empty box (on the web it does not blink when the device asks for reduced motion).
- Kept: one labelled field for screen readers; `autocomplete="one-time-code"` / `AutofillHints.oneTimeCode` (phone offers the code); paste of a full code (also `123 456`); auto-advance; Backspace; digits only; digits left to right on Arabic pages; 6 digits auto-submit in the apps as before. Recovery-code field unchanged.

## How (web)

- New `apps/api/src/ui/code-field.ts`. One input can only line its digits up over evenly spaced boxes, so the wider gap with the dash needs the digits drawn into the boxes. A small inline script does this (copies digits into the boxes, strips non-digits, handles paste, keeps the caret at the end). It is allowed by its **sha256 hash only** (`CODE_PAGE_CSP` = the existing page policy + `script-src 'sha256-...'`); no network, no storage, no `unsafe-inline`. Sent by the MFA and Recovery codes controllers only.
- Without script the page falls back to the 1 Dec layout (evenly spaced gray boxes, typed over), see `web-no-script-fallback.png`.

## How (apps)

- New `CodeBoxes` widget in each app (Work `apps/mobile/lib/src/ui/widgets/code_boxes.dart`, School `apps/mobile/lib/core/widgets/code_boxes.dart`): a row of boxes with one real, invisible `TextField` on top. No overlap with the parallel Work app PR work#173.

## Checks [V]

- Web, Chromium with the real CSP header: script runs with no CSP error; type `12a34` -> `1234`, Backspace -> `123`, paste `123 456` -> `123456` in all six boxes; English, Arabic, phone width, no-script. Screens in this folder.
- CI green on all three PRs (Identity verify incl. updated page/CSP tests; Work and School Flutter analyze + tests). No Flutter SDK in the agent container, so the app screens were not rendered here **[U]** look on device.

## Screens

- `web-en-typing.png` (Work colours, typing, caret in 5th box), `web-ar-full.png` (Arabic), `web-phone-full.png` (phone width), `web-no-script-fallback.png`.
