# Owner test fixes (16 Dec 2026)

Tamer tested the new look (work#172) on Testing (APK 1.0.44, iPhone 1.0.58) and asked for these fixes:

1. "The upper right profile icon does not show employee image." The app read the photo only once, at sign-in, so a failed first read or a photo added later never showed. Home now reads it again when it opens without one, and on every pull to refresh.
2. "The clock should be only hh:mm." Done. The clock updates at each new minute and when the app comes back to the screen.
3. "The app is stuck and sometimes clock is stuck." The clock was redrawn every second under a glass blur. There is now no per-second redraw. The clocks have their own layers, the blur is lighter, and the page has its own layer under the glass bar. The clock is also refreshed when the app resumes, which fixes a clock left on an old time.
4. "When scroll in home to down it should fade to animate clock small size... show me." While scrolling, the big clock shrinks and fades as it rises. The burgundy bar fades in, the small time grows in from large to its small size, and then the punch button appears. Only the clocks follow the scroll. Video from the real app: `screens-fixes-1/home-scroll-clock-fold.mp4`, with steps in `home-scroll-clock-fold-steps.png`.

PR: https://github.com/munaxa/munaxa-work/pull/173. `flutter analyze` reports no issues, and all tests pass, including the new `test/time_card_test.dart` with 4 tests. Not deployed yet: the next Testing app builds pick it up after merge.

## Second round (same morning)

- "Better to leave clock in section fixed... the white big card will scroll." The time card no longer scrolls. The white card slides up over it, and the small clock bar comes in as the card reaches the top. This replaces item 4's shrinking clock.
- "What if the map was the background for the clock in section, and deleted from down?" Done. Munaxa's map shows through the burgundy, the place name sits in a pill, and the map card further down is gone. The contrast test still passes.
- "When navigating to another tab sometimes it still shows this tab." Tabs now switch at once, without a cross-fade.
- "The old app was smoother." The tab bar has no live blur on Android (the blur stays on iPhone), and nothing under the clock is redrawn while scrolling.

Video: `screens-fixes-2/home-map-behind-clock-card-slides-up.mp4`, with steps in `home-map-behind-clock-steps.png`. Same PR, munaxa-work#173. All 153 app tests pass.

## Third round (same morning)

- "Remove worked for sentence and today shift sentence with progress bar." Both are gone.
- "When scroll down remove the small size clock with button." The clock section stays still and no small bar comes in.
- "The background map is not visible or it have ugly design." The map is now a clear band at the foot of the clock section, with the burgundy fading into it and the place name in a white pill.
- "Unify the background M logo on all tabs." The faint M sits at the same height on Home, Leave, Pay and Team.
- "In iOS, if I left the app in background then open it, it lags and switches between tabs but doesn't show the tab page." The likely cause was the live map, a native map view inside the Flutter page that iOS redraws on return. Once the map has drawn, Home now shows a still picture of it, kept for that place, with an OpenStreetMap credit, so no live map view stays on screen. This was not checked on a real iPhone, because the container has none; it needs Tamer's next test.

Pictures: `screens-fixes-3/all-tabs-one-watermark.png` and the video `screens-fixes-3/home-scroll-clock-stays.mp4`. Same PR, munaxa-work#173 (commit e17a602). `flutter analyze` reports no issues and all 149 tests pass (3 screenshot tests skipped).
