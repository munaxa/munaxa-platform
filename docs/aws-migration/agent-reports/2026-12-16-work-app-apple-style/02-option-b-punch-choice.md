# Option B: how the person chooses the punch (MOCKUP ONLY)

Owner: "If we choose B, how the user will choose clock in or out or shift?"

Today the app shows a grid of 8 punch choices with the suggested one already picked, then a "Punch: ..." button. In B the same 8 choices stay, with fewer taps for the usual case:

1. [Before work](screens-round-3-punch/1-before-work.png): no punch yet, so the big button says **Start work**.
2. [At work](screens-round-3-punch/2-at-work.png): after the clock-in the same button says **End work** (same suggestion rule as today, `suggestedPunch`).
3. [Tap a chip](screens-round-3-punch/3-tap-break.png): chips Work / Break / Hourly leave change the button (Start break / End break, Go out / Come back).
4. [Tap •••](screens-round-3-punch/4-all-choices.png): a sheet with all 8 punches in pairs (Work, Break, Hourly leave, Overtime), then "Punch: ...".

The shift is not chosen: its times come from the schedule HR sets, as today. Nothing built. All frames: [sheet.png](screens-round-3-punch/sheet.png).
