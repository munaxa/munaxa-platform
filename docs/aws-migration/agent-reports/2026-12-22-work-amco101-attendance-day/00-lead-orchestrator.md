# Work attendance day screen for AMCO101 (22 Dec 2026)

Owner ask (Tamer, 22 Dec 2026 17:03 UTC): "Show me attendance day screen for amco101".

## What was done

- **[V]** AMCO101 is the Testing employee "Connector Test 101", loaded for the fingerprint
  connector test (see `2026-12-22-fingerprint-connector-100-employees/`).
- **[V]** Testing was left OFF (owner said earlier that evening not to start it). The Work admin
  website was run in the session container instead, against a small fake API, and the page
  `/attendance/days/<employment>/<date>` was screenshotted in English and Arabic.
- **[V]** Code shown: munaxa-work branch `claude/project-thread-mc6f7g` at `784393a`
  (PR munaxa-work#195, still open at the time), so fingerprint punches show the site name
  in the Device column instead of "Captured offline". On `main` today that cell still says
  "Captured offline".
- **No real data.** Every clock time, the site name "Main site (sample)" and the position
  "Site technician (sample)" are made up. The real site's punches are real people's times and
  stay out of the repository and this report.

## Pictures

- `amco101-day-en.png` English
- `amco101-day-ar.png` Arabic

## Sample day shown

21 Dec 2026, Asia/Amman, expected 08:00 to 16:00. Fingerprint clock in 08:04, clock out 16:12.
Worked 488 min, 8 min overtime candidate, no exceptions, no corrections.

No code, AWS or Testing change was made.
