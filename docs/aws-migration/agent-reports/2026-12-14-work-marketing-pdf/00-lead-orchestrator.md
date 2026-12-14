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
