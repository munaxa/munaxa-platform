# Work app: Home scroll, You tab, leave month by month, attendance period, first four requests, lag (16 Dec 2026)

Tamer asked for these fixes on 16 Dec 2026 at 20:06 UTC, after the Apple-style app (work#172/#173). He changed some of them after seeing the pictures, and added the map and lag items. PR: https://github.com/munaxa/munaxa-work/pull/181 (branch `claude/project-thread-niw3it`).

## What changed

1. **Home: the big card would not stop or scroll back while it was moving.** Cause: Home's scroll took touches only through its children (`hitTestBehavior: deferToChild`). While a scroll glides, Flutter ignores touches on the children, so no touch reached the scroll. Now the scroll takes every touch. Over the clock section at rest, the time card also gets the touch, so taps still punch. While the card is moving, a touch only stops it. Dragging on the clock section now moves the white card too.
2. **"You" tab.** The picture at the top right is gone. The last tab of the bottom bar is "You" ("أنت"), showing the employee's photo (or initials). In Arabic the bar is mirrored, so it sits at the left end.
3. **Annual leave: "Up to end of year".** This is one line in the balance details, not a separate card (owner's change). It shows what has been earned by this month: 1.75 days in the first month, 3.5 in the second, and so on, reaching the employee's own yearly days in December (14, 18 or 21, from HR's rule or the person's own days). Its note says "1.75 days added each month, 21 days by the end of the year". A new employee starts from 0 with nothing brought over. Someone who joins mid-year earns only the share for the months left (owner confirmed). Server: leave balance views now include `earnedByMonth`, each month with the running total earned by its start. It is worked out with the same rule as `notYetEarned` (work#124), so December always equals the year's days exactly.
4. **My attendance by period.** Owner's change: only "Last 7 days" (the default) and "Pick dates" (up to 92 days, at most a year back). The arrows move one period at a time. The server returns at most 31 days per read, so the app reads longer periods in parts.
5. **Leave tab.** My requests and my overtime/expenses show the newest 4, with "Show N more" and "Show less".
6. **Home map** (owner, 20:33 and 20:47 UTC). The "Near …" label is small in the top corner of the map (top right in Arabic), so the middle and the dot stay clear. The map is zoomed out one step (15 to 14).
7. **Lag** (owner, 20:50 UTC). Every scroll frame used to redraw the whole top of Home (burgundy, clock, map), because the dimming over it shared one layer. Now the time card, the dimming and the page each have their own layer; a test checks that the time card is not redrawn during a scroll. Tabs used to be rebuilt from nothing on every switch (new reads, layout and map). Now a tab opened once stays built underneath (`IndexedStack`, timers off while hidden), so switching back is instant and keeps the scroll position. A switch more than 30 s after the last refresh quietly reads the data again.

## Checks

- `flutter analyze`: no issues. App tests: 159 pass (new: `test/home_leave_attendance_test.dart`, plus scroll-stop and no-repaint tests in `test/time_card_test.dart`).
- Server: new unit test for `earningByMonth`, and an integration check of `earnedByMonth` in `leave-yearly-days.test.ts` (run in CI).
- Security review: 0 Critical, 0 High, 0 Medium, 0 Low, 4 Info. Report: `2026-12-16-work-app-home-leave-attendance-security-review/` (platform#488).
- CI on the PR first failed only because Docker Hub refused image pulls (429 Too Many Requests), not because of the code.

## Pictures

`screens/`: You tab, Up to end of year (February and December), attendance (Last 7 days + Pick dates), first four requests, and the map label in the corner. All are English and Arabic, from the real app. The real map can only be drawn on a phone, so the pictures show a stand-in map.

## Not deployed

Testing is off. The new APK and iPhone builds come from the PR's merge (Mobile Testing APK / iPhone workflows).
