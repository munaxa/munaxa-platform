# Glass tab bar, Android, and the build

16 Dec 2026 (Amman). This report covers the owner's last asks in thread "/apple-design:apple-design".

## Owner decisions

- "Now approved as we agreed": build the design in the Work app.
- "Tab bar should be classy", "Glassy", "Like little transparent", "Show me". Round 12 drew a floating frosted glass bar with Home, Leave, Pay and Team. The selected tab sits on a frosted pill. See `screens-round-12-glass-tab-bar/`.
- "How the android will look?" Android looks the same, because it is one Flutter app. Only the phone around the app is different: the status bar, the camera hole and the gesture line. See `screens-round-13-android/`.

## Build: munaxa-work#172

The PR is https://github.com/munaxa/munaxa-work/pull/172, on branch `claude/project-thread-kv5ais`, in `apps/mobile`:

- `lib/src/ui/widgets/time_card.dart` (new) contains `HeroBackdrop` (burgundy, with the M on the physical right), `HeroPanel`, `GlassCircle` (48 px), `MeButton` with `showMePanel`, `HeroTitle`, `HeroFigure`, `HeroButton`, `GlassTabBar` and `MunaxaRefresh` (the M fills in, the ring turns, and with reduced motion it only fades).
- `screens/home_screen.dart` has the time card (big live clock, shift line, one punch button plus •••), the panel with the cards, and the compact clock bar that appears after the punch button scrolls away.
- `widgets/punch_choices.dart` now has `PunchPicker` (button plus •••) and `showPunchChoices` (a sheet with all 8 punch types). Nothing is sent until the big button is pressed.
- `screens/shell.dart` uses the glass tab bar with `extendBody`, and the Me tab is gone. Notification deep links still work.
- `screens/me_screen.dart` has a panel mode with Done. `widgets/common.dart` `PlainPage` now has the burgundy top, the panel and the Munaxa refresh, and is used by Leave, Pay and Team.
- On `leave_screen.dart` and `pay_screen.dart`, the first balance with "New request", and the latest net pay with "See the details", now sit on the burgundy top.

Checks: `flutter analyze` reports no issues, and `flutter test` passes in full. The tests were updated for the tab keys, the Me button and the ••• sheet. The Android and iPhone tap target and contrast guideline tests pass on every tab and on Me. Real screen pictures, rendered by the app's screenshot tests, are in `screens-built/`.

Still open: the build is not deployed, so CI must build the new APK and iPhone build. Nothing server-side changed.
