# Munaxa Work marketing brochure (PDF, English + Arabic)

Thread "Make Munaxa Work marketing PDF", 14 Dec 2026. Owner ask (20:14 UTC): "We need marketing pdf to
attach with marketing emails". Owner follow-ups: the first draft used old screens (20:29 UTC), so the
screens were retaken from the latest Work; "Create a formal linkedin post, show me" (20:29 UTC);
"Don't merge when finished" (20:38 UTC), so **this report PR stays open for the owner**.

## Result [V]

- Owner 20:47 UTC: "pdf pages to attach with marketing email not brochure", email info@munaxa.com,
  mobile 0790809686. So `pdf/` holds **four stand-alone one-page PDFs per language** (each with the
  logo and the contact line, attachable on its own, 0.36-0.62 MB each) plus `all-pages` files
  (1.3-1.5 MB). Arabic is full right to left. Previews: `preview-en.jpg`, `preview-ar.jpg`.
- Pages: (1) cover "HR, attendance and payroll, made for Jordan", aimed at companies of 20 to 200
  people moving off Excel; (2) payroll; (3) attendance and leave; (4) employee website and app, what
  else is included, and a "Book a free 30-minute demo" call to action.
- "Munaxa" / "Munaxa Work" stays in Latin letters in the Arabic file (owner rule 1 Dec).
- No prices and no certification or legal claims (Munaxa is not yet a registered company).
- Contact on every page: munaxa.com, info@munaxa.com, 0790809686 (owner, 14 Dec).

## Every claim is built [V]

Checked against munaxa-work main `585ce6a`: SSC employee and company shares, income tax from yearly
brackets with exemptions and tax certificate, provident fund (work#154), 13th/14th salaries
("Extra salaries a year"), overtime/bonus/loans/end of service in the run, payslips with company logo
(work#131), bank transfer list with IBAN and payroll journal, 29 Excel reports
(`apps/admin/src/reports/catalogue.ts`), clock-in only inside work sites keeping only the site name
(work#101), missed-punch requests (work#151), 14 usual leave types incl. Hajj, marriage, paternity,
bereavement and hourly (`usual-leave-types.ts`), approval steps with company doctor, time limits and
stand-ins, employee website /me and /team, Android app with push, passkeys (work#168). iPhone is
written as "coming soon" (no Apple developer account yet). "To the fils" refers to the 12 Dec check
against three real accountant payslips (report 2026-12-12-work-payroll-vs-real-payslip).

## Screens [V]

`screens/` holds the admin Home, Attendance, Payroll and employee Home in English and Arabic, taken
on 14 Dec from munaxa-work main `585ce6a` running locally (admin and employee portal in `next dev`)
against a small mock API with made-up sample people (company "Al Noor Trading"). The @munaxa
packages were built from munaxa-platform main source because the session token cannot read GitHub
Packages. Phone pictures are the 13 Dec app builds (home with clock-in map, request chooser). No
Testing environment was started and no AWS call was made.

## LinkedIn post

The owner asked for a smaller picture in LinkedIn's standard size and no mobile number, then wrote
"Approved but replace it with the scheduled one for tomorrow" (14 Dec, 21:1x UTC). The approved post
(picture `linkedin-post-1200x627.jpg`, 1200x627, text without the mobile number) is **scheduled** on the
Munaxa LinkedIn page through Socialync for **15 Dec 2026 08:00 UTC (11:00 Amman)** (moved from 16 Dec at the owner's ask), post id
`RVS0CbLu2laUdPTnPLdn`. The post that was already in that slot (`L9K8I2CPRPVHwZHm7Uu2`, "Most HR teams do
not have a people problem...") was cancelled. The owner then asked for the same post on Facebook and Instagram: it is scheduled through Metricool (brand "Munaxa", post 468450183) for the same time, 15 Dec 11:00 Amman. An older bilingual Facebook/Instagram post ("Grow your company. Not your paperwork", 16 Dec 11:00 Amman, it lists hiring and performance features that Work does not have) was taken off the schedule at the owner's pick ("Cancel it"): Metricool's connector has no delete, so it was turned into a draft, which does not publish.
The PDF pages still show the mobile number 0790809686, as asked on 14 Dec.

## Files

Brochure sources (text in `copy.json`, HTML builder, Playwright renderer, cropped screens, mock API)
are in the project files under `marketing/2026-12-14-work-brochure/source/`.

## Addendum 15 Dec: LinkedIn reel "ask for leave from the phone"

Owner ask (15 Dec 20:48 UTC): "Create a reel on how request a leave from mobile to post in linked in, the employee
name is Sally Haj". Built a 32-second vertical video (1080x1920, H.264, silent audio track, 9 MB):
intro, 9 captioned steps on a phone frame with tap marks, closing card (munaxa.com, info@munaxa.com, no mobile
number, no prices). Preview: `leave-reel-preview.jpg`. The video itself is in the project files
(`marketing/2026-12-15-work-leave-reel/`), not in git.

The phone screens are the real Work app (munaxa-work main fd29661), drawn by Flutter 3.50.1 widget tests with the
app's own fonts and the test sample company (Al Noor Trading, manager Karim Jaber); only the employee's name was
changed to Sally Haj and the sample request list shows the new request after sending. Nothing was committed to
munaxa-work; the scratch test and data diff are kept with the video sources. Not posted: it waits for the owner's
approval of the video and caption.

Owner approved on 16 Dec 00:16 Amman ("Post in linkedin and facebook and instagram today at best time"). Scheduled for
16 Dec 10:00 Amman (Facebook peak hours and the LinkedIn page's best window, Wed 9 AM to 12 PM): LinkedIn via Socialync
(post S58uBnFal9tCK2iIthbo), Facebook and Instagram reels via Metricool (post 470183807), with the caption shown in the thread.

## Addendum 21 Dec: iPhone wallpaper and "Payday" post

- Owner (21 Dec 01:04 Amman): "Can you create munaxa iphone 16 wallpaper for me?" Four 1179x2556 wallpapers
  (A Glow, B Contour on Munaxa navy, C Outline, D Daylight) drawn from the Munaxa symbol in `@munaxa/platform`
  (smoothed with a distance field so the mark stays crisp at full size). Preview: `iphone-wallpapers-preview.jpg`;
  files in the project folder `designs/2026-12-21-munaxa-iphone-wallpaper/`.
- Owner (01:06): "new post for work on all three social today at 10 am". Drafted "Payday, without the spreadsheet."
  (1080x1350, real payslip screen from the Work app at main, sample data, employee Sally Haj), shown with its caption;
  owner tapped "Yes, schedule it" (01:10). Scheduled 21 Dec 10:00 Amman: LinkedIn via Socialync
  (oa2Qezue0g2v69CqbQSV), Facebook and Instagram via Metricool (477582057). Picture: `payday-post.jpg`. Every claim is
  a built feature (SSC, yearly-bracket income tax, provident fund, 13th/14th, bank transfer list, payroll journal,
  payslips in the app, checked against accountant payslips on 12 Dec).

## Addendum 21 Dec (06:20 Amman): wallpapers round 2

Owner: "Challenge your self in iPhone wallpaper design". Five new 1179x2556 wallpapers, rendered by code with real
lighting on a smooth 3D height map of the Munaxa mark: A Liquid glass (the mark as refracting glass over colour),
B Silk (the mark pressed into draped maroon satin), C Wadi Rum dusk (the mark as the sun rising behind desert
mesas), D Gold pattern (8-point star pattern with a gold mark in a medallion), E Stardust (the mark made of
particles in a night sky). Preview: `iphone-wallpapers-round2-preview.jpg`; files in the project folder
`designs/2026-12-21-munaxa-iphone-wallpaper/round-2/`.

## Addendum 21 Dec (06:35 Amman): wallpapers round 3, mark only hinted

Owner: "Good but try something not M obvious". Four wallpapers where the mark is only suggested: extreme close-ups of
its rounded strokes as glass (night and day versions, a pair for iPhone dark and light mode) and as grooves in silk,
and a gold contour map whose hills follow the strokes. Two ideas were dropped after checking: scattered 3D capsules
(they read as medicine pills) and light beams (they read as an X). Preview: `iphone-wallpapers-round3-preview.jpg`;
files in `designs/2026-12-21-munaxa-iphone-wallpaper/round-3/`.

## Addendum 22 Dec (23:58 Amman): Munaxa Docs LinkedIn post, search by number

Owner: "Post now on linkedin about docs and its feature, use document search by number screenshot". No existing
screenshot searched by number (the stored ones searched the words "procedure" and "batch"), so a fresh one was taken
from munaxa-docs main `fadd9a3` (the new "Reading desk" look). The real search screen and app frame were rendered
from the Docs code in a scratch copy, with the platform packages built from munaxa-platform main, user Sally Haj,
and the search `SOP-2026-0014`. Image 1080x1350 "Type the number. Find the document." with features that are built
in Docs: approval steps, numbered revisions with the number on approved copies, check out and check in, audit trail,
retention and legal hold, Arabic and English. No prices, no mobile number.

The owner approved the exact text and image on a decision card. It was published on the Munaxa LinkedIn page on
22 Dec at 23:59 Amman through Socialync:
https://www.linkedin.com/feed/update/urn:li:share:7541245804871823360

Preview: `docs-search-post-preview.jpg`. Files are in the project folder `marketing/2026-12-22-docs-search-post/`.
