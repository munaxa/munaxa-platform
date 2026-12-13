# Work app: one "No connection" bar at the top, nothing sent while offline (13 Dec 2026)

Owner (Tamer, 13 Dec 2026, Amman evening): with Testing off, the iPhone app (which now stays signed
in, work#156) still opened and could be browsed. Asked whether it should refuse to open. Recommended
and chosen ("Build no connection"): keep it openable on what it last loaded, show a clear
"No connection" bar at the top with the last update time, and turn off every action until the server
is back; keep the fingerprint lock. Also: the old "no connection" note at the bottom was readable in
light mode but not in dark mode. Owner asked whether this would mean two bars: no, one bar.

## Owner decisions

- Keep the app openable without the server; bar at the top; every action off while offline. [V]
- No offline punching stays as decided on 10 Dec 2026. [V]

## What changed: munaxa-work#161 (MERGED `203bc5a`)

PR: https://github.com/munaxa/munaxa-work/pull/161 (Android and iPhone app only; no server change).

- The app now notices when the Munaxa Work server cannot be reached: no internet, a timeout, an
  Identity token refresh that cannot reach, or a gateway answer 502/503/504 (what the phone sees
  while Testing is switched off). Any other answer from the server counts as reached. [V]
- **One bar at the top of every screen**, pages and pop-up sheets included: "No connection to
  Munaxa Work", "Last updated 19:25. Nothing can be sent until it is back." Amber in both themes,
  English and Arabic ("Munaxa" stays in Latin letters). Tap it to check again; it also checks every
  15 seconds and when the app comes back to the front. [V]
- **The old bottom note is removed**, so there is only one bar. It used the page's text colour as its
  background, which in dark mode is near-white behind white text: that was the unreadable bar. [V]
- **Every action that sends is faded and does nothing but say why** ("Not available while there is
  no connection to Munaxa Work."): punch, New request, Ask for leave and Ask for a letter tiles, the
  Send button in the leave, overtime/reimbursement, letter and missed-punch sheets, attach a file or
  photo, cancel or withdraw a request or claim, approve and decline, Ask HR to fix a punch, change
  password, sign out other devices, mark an announcement read. Reading screens (balances, payslips,
  requests, attendance) keep what they last loaded. [V]
- When the server answers again the bar goes and every open screen loads again by itself. [V]
- Sign-in and session logic are unchanged, so no new security review was needed. [V]

## "Reimbursement" breaking onto two lines

The owner's screenshot was from the older iPhone build 1.0.18, which had separate Overtime and
Reimbursement buttons. Current main (item 25, work#159) has one "New request" button and a choice
list; checked in English and Arabic: no word breaks (screenshots `request-chooser*.png`). Nothing to
fix. [V]

## Tests

- New `apps/mobile/test/no_connection_test.dart`, 5 tests: bar at the top with "Last updated", old
  note gone, data still shown; a 503 from the gateway counts as no connection; punch and New request
  blocked with no request sent; the bar goes and actions work again once the server answers; Arabic
  dark-mode bar text contrast above 4.5:1. [V]
- `flutter analyze`: no issues. `flutter test`: all tests pass (Flutter 3.50.1, as in CI). [V]

## Screenshots (from the app's own screenshot tests)

| | Light | Dark |
|---|---|---|
| Home, English | ![](screenshots/no-connection.png) | ![](screenshots/no-connection-dark.png) |
| Home, Arabic | ![](screenshots/no-connection-ar.png) | ![](screenshots/no-connection-ar-dark.png) |
| Leave tab (New request faded) | ![](screenshots/no-connection-leave.png) | ![](screenshots/no-connection-leave-dark.png) |
| New request choice (no wrap) | ![](screenshots/request-chooser.png) | ![](screenshots/request-chooser-ar.png) (Arabic) |

On an iPhone-shaped screen (owner asked about the Dynamic Island): the bar's colour runs behind the
island and the phone's clock, and its text starts below them (the bar respects the phone's safe area). [V]

| | Light | Dark |
|---|---|---|
| iPhone top, English | ![](screenshots/island-no-connection.png) | ![](screenshots/island-no-connection-dark.png) |
| iPhone top, Arabic | ![](screenshots/island-no-connection-ar.png) | ![](screenshots/island-no-connection-ar-dark.png) |

## Status

- Not deployed. Testing stays off until Tamer says start. The next Android APK and iPhone build come
  from the Work CI run on main after the merge. [V]
