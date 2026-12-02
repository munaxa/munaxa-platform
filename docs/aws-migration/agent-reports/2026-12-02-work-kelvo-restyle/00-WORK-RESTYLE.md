# Munaxa Work restyle after the reference HR dashboard (2 Dec 2026)

**Result: built in munaxa-work#99 (branch `claude/project-thread-ehjqx4`), checks green locally, waiting for Tamer to look at the screenshots before merge. Nothing deployed; Testing unchanged.**

## The ask

Tamer (2 Dec, 10:33 Amman) sent a phone video of a commercial HR dashboard template ("Kelvo", demo at `demo.codeandchill.store/kelvo`) and asked to make Munaxa Work look and move like it. Follow-ups:

- Decision card, 10:49 UTC: **dark side menu like the demo** (recommended keeping the light menu of 1 Dec; owner chose dark).
- Message, 10:49 UTC: **use the Munaxa Work colours.**

The demo host is blocked by the cloud network policy, so the video was the reference. The template is a paid product: only its layout ideas and motion were used. No code, assets, icons, illustrations, names or text were copied; everything is Munaxa's platform components and Work's palette.

## What changed (munaxa-work#99, `apps/admin` only)

| Area | Change |
|---|---|
| Side menu | Deep maroon (`#511531` to `#370b1f`, Work `--primary-900/950`), white text, current page as a pale `#f0d6de` pill with maroon text. Logo on a white tile so the maroon mark stays visible (the 30 Nov dark rail failed on that). Theme variables on `.work-rail`; platform 1.6.1 components unchanged. |
| Top bar | Breadcrumb (group / screen), "Go to a screen" search (Ctrl/Cmd K, platform `CommandPalette`, searches only the screens the person may open), clock (client-side, Latin digits), account menu (platform `UserMenu`: switch company, two-step sign-in, sign out). |
| Home | Summary line; "Today at work" card (ring present/expected, bar on time/late/absent/not in yet, counts); payroll card from `GET /payroll/dashboard` (only with `payroll.read`); decisions with icons and a count; stepped "Get started"; screen tiles with icons. |
| Motion | Page cascade, counting numbers (platform `CountUp`), ring and bar draw in, link cards lift, buttons press, rows/tabs ease. All under `prefers-reduced-motion: no-preference`. |
| Fix | Recruitment menu icon had two empty `<line>` elements. |

New reads: one (`/payroll/dashboard` on the home, permission-gated). No API, schema or permission change.

## Checks

- Local preview: platform **1.6.1** rebuilt from munaxa-platform `d0a29ec` (the version Work pins), Work admin in a scratch install, a sample-data stand-in for the Work API serving the admin's own test fixtures.
- `tsc` and `eslint` clean; `vitest` 916 passed (8 new in `home/home-cards.test.tsx`).
- Screenshots: English, Arabic (RTL), dark, phone, search open, account menu open; plus a motion video. In the project files at `designs/2026-12-02-work-kelvo-restyle/`.

## Not done / next

- Menu count badges (the demo's red counts beside items) would need reads on every page; left out.
- Other screens get the new menu, top bar and motion, but keep their own layouts. Restyling Attendance, Leave and Payroll pages one by one (the demo's rota timeline, payroll stepper) is a possible next step.
- Merge after Tamer looks at the screenshots. Deploying to Testing needs his yes.
