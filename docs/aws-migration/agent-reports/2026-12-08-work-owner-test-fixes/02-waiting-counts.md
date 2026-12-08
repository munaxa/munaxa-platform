# Addendum 02: what waits for a manager (Team tab number, bell, app icon, /team bell)

Date: 8 Dec 2026. Pull request: munaxa/munaxa-work#138.

## What the owner asked
Tamer asked whether a manager sees a bell or a number when a leave request waits for their
approval. Neither existed: the app showed only the Approvals tile on Home. He asked to see a design
first. Mockups (English and Arabic) are in project files
`designs/2026-12-08-work-pending-counts/`. He picked: "Application icon is ok, A and B and D also
ok. Go". E (a number beside each heading on the website) was not picked and was not built.

## What was built
- **A, app Team tab:** a red number while requests or claims wait for the manager's answer.
- **B, app Home bell:** a bell beside the initials with the same number. Tapping it lists who asked and
  for what; an item or "See all" opens My team, where the manager answers.
- **App icon:** a mark on the app icon through the `app_badge_plus` package (MIT). The phone decides
  how it looks: a dot on most Android phones, a number on Samsung and similar launchers, a number on
  iPhone. It is cleared at sign-out. A push notification in the tray also shows the Android dot.
- **D, /team website:** a bell with a number in the top bar. It is a native disclosure that works
  without script. It lists what waits and links to each card on the page.

There is one rule everywhere: only items on the manager's own step count. Requests still with the
company doctor or already with HR are not counted. In the app, the tab, the bell, the Approvals tile
and the icon read one list, loaded with My team's data. It refreshes on push, on returning to the
app, and after each decision.

## Checks
- App: `flutter analyze` is clean, and `flutter test` passes 101 tests, including the new
  waiting-counts test in English and Arabic.
- Website: new unit test `waiting.test.ts`. Lint, typecheck and build run in munaxa-work CI on #138.

## Not done
Not deployed. Needs a new APK and a Work deploy at the next Testing start. While the app is closed,
the icon number on Samsung phones updates only when the app next opens, or through the push
notification itself.
