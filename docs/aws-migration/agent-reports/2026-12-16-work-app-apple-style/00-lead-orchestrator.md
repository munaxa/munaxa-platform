# Work app Home in Apple style: MOCKUP ONLY

Date: 16 Dec 2026 (Amman). Owner ask: "How the mobile app will look if you use this skill? Show me" (the Apple design skill).
Nothing built, no code change, no feature added. Same data and the same buttons as Work app 1.0.42.

## Pictures

- [sheet.png](screens/sheet.png): today's Home beside the redesign (light, dark, Arabic, scrolled down)
- [0-today.png](screens/0-today.png), [1-apple-light.png](screens/1-apple-light.png), [2-apple-dark.png](screens/2-apple-dark.png), [3-apple-arabic.png](screens/3-apple-arabic.png), [4-apple-scrolled.png](screens/4-apple-scrolled.png)

## What changes, and the guideline behind it [R]

Citations name Apple's page and heading; the skill copy used has no Apple page text, so they are paraphrased and not checked against the live pages [U].

1. **No burgundy band; a large title "Hello, Yazan" on the page.** `branding`: the brand defers to content; brand colour is kept for the main action and status. A faint burgundy wash at the top keeps the identity.
2. **Signature: the "Today" ring.** Worked time drawn as a ring around the live clock (5 h 12 m of the 08:00-16:00 shift), with what is left under it. It shows data the card already has (worked so far, shift times). The map strip is replaced by a "Head office" place pill (location checked).
3. **Clock out as a full capsule button with Break beside it.** `buttons › Style`: one prominent action per view.
4. **Missed punch as one row with a Fix button**, not a separate block.
5. **Leave days, Requests and Recent requests as grouped inset lists** (rows with a chevron, values on the right) instead of a two-column card grid. `lists-and-tables`.
6. **Floating translucent tab bar** with filled symbols and a tinted pill on the selected tab; same five tabs (Home, Leave, Pay, Team, Me). Glass only on the bar, never on content (`liquid-glass.md`, `tab-bars`).
7. **Bell and avatar as 44 pt round buttons** (`accessibility`: 44 x 44 pt default target).

## Checks [V] (computed from the hex values)

Light: muted text on card 5.6:1, on page 5.1:1; white on Clock out 10.9:1; status pills 5.8-6.1:1.
Dark: muted on card 6.9:1; white on Clock out (#B8457A) 5.0:1; pink text on tint 6.3:1; status pills 7.8-8.3:1.
Smallest text 11 pt (tab labels and badges). Arabic mirrored (RTL); "Munaxa" stays in Latin letters.

## If the owner wants it built [O]

Flutter only (apps/mobile theme.dart + home_screen.dart + shell.dart), no API change. Needs the owner's yes first (owner rule 2 Dec). Same look could then go to Leave, Pay, Team and Me.
