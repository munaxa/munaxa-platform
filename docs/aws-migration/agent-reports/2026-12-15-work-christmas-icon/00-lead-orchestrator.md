# Work app Christmas icon: design only (15 Dec 2026)

**Owner ask (Tamer, 15 Dec 18:31 UTC):** "Dont build anything for now, but show me work Christmas icon".

**Result:** three Christmas versions of the Munaxa Work app icon, drawn on top of the real icon, shown next
to the current icon on iPhone and Android home screens with light and dark wallpaper. **Nothing was built:**
no app code, no app icon files, and no seasonal icon switching were changed or added. [V]

## Starting point [V]

- Real icon: `munaxa-work` `apps/mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png`
  at commit `fd29661` (white Munaxa mark on maroon `#6E1E43`; Android uses the same mark as an adaptive
  icon, `ic_launcher_background` `#6E1E43`).
- The mark is unchanged in every version; only decorations were added on top.

## The three versions

| Version | What it adds | Small-size note |
| --- | --- | --- |
| A · Hat | Red Santa hat with white trim and pompom on the left peak of the mark | Clearest at 40-60 px; still reads as Munaxa |
| B · Snow | The same hat, plus falling snow and a snow bank at the bottom | Snow dots fade below 60 px; snow bank reads as a pale strip |
| C · Lights | A string of coloured Christmas lights draped over both peaks | Lights become small coloured dots at 40 px |

Recommendation for a single choice: **A · Hat**, because it stays the most recognisable at home-screen size. [R]

## Pictures (screens/)

- `1-all-icons.png`: current icon, A, B, C side by side.
- `2-iphone-home-light-dark.png`: iPhone home screen (60 pt icons, rounded square), light and dark wallpaper.
- `3-android-home-light-dark.png`: Android home screen (round launcher mask), light and dark wallpaper.
- `4-small-sizes.png`: each icon at 180, 120, 60 and 40 px.
- `icon-*-1024.png`: full-size 1024 px artwork for each version.

The other app icons on the mock home screens are plain placeholders, not real apps.

## How it would reach phones later (not built, needs owner yes)

As explained in the project chat: phones only switch to icons already packed inside the app, so one app
update would add the Christmas icon(s) and the server could then switch them on and off by date. iPhone shows
a short "You have changed the icon" message on each switch; some Android phones close the app briefly. This
is a new feature and is **not approved**; owner rule: propose first, build only after a yes. [O]

Copies of the pictures are also in the project files at `designs/2026-12-15-work-christmas-icon/`.
