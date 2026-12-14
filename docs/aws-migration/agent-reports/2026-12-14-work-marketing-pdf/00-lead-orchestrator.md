# Munaxa Work marketing brochure (PDF, English + Arabic)

Thread "Make Munaxa Work marketing PDF", 14 Dec 2026. Owner ask (20:14 UTC): "We need marketing pdf to
attach with marketing emails". Owner follow-ups: the first draft used old screens (20:29 UTC), so the
screens were retaken from the latest Work; "Create a formal linkedin post, show me" (20:29 UTC);
"Don't merge when finished" (20:38 UTC), so **this report PR stays open for the owner**.

## Result [V]

- Two draft brochures, 4 A4 pages each, made for email: `Munaxa-Work-brochure-EN-draft.pdf` (~1.4 MB)
  and `Munaxa-Work-brochure-AR-draft.pdf` (~1.2 MB, full right to left). Previews:
  `preview-en.jpg`, `preview-ar.jpg`.
- Pages: (1) cover "HR, attendance and payroll, made for Jordan", aimed at companies of 20 to 200
  people moving off Excel; (2) payroll; (3) attendance and leave; (4) employee website and app, what
  else is included, and a "Book a free 30-minute demo" call to action.
- "Munaxa" / "Munaxa Work" stays in Latin letters in the Arabic file (owner rule 1 Dec).
- No prices and no certification or legal claims (Munaxa is not yet a registered company).
- **[O] Open:** the contact email and phone number on the last page are yellow placeholders until the
  owner gives them. munaxa.com is already there.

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

A formal LinkedIn post was drafted and shown to the owner in the thread. It is **not posted**: the
Munaxa LinkedIn page (via Socialync) and Facebook/Instagram (via Metricool) are reachable, but
nothing is published until the owner approves the exact text and picture.

## Files

Brochure sources (text in `copy.json`, HTML builder, Playwright renderer, cropped screens, mock API)
are in the project files under `marketing/2026-12-14-work-brochure/source/`.
