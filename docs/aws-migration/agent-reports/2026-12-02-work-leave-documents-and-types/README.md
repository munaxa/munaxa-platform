# Work: leave documents, hourly leave and HR-made leave types (2 Dec 2026)

**Owner asks (2 Dec, via the project chat):** "Add company doctor role" (16:57 UTC); "add a place to
attach a document in leave request, also the HR should have ability to add different leaves and
assign workflow for them" (17:00); "The HR can create leave types to let employees choose the right
leave, like sick, annual, hourly, maternity" (17:01).

**Result:** munaxa-work#104 (ADR-0086) **MERGED `46f7172`**. Built, tested on the local stack and
security-reviewed (clear). Nothing was deployed. Testing stays off until the owner says start.
Follow-on work (overtime and reimbursement) is in
[2026-12-02-work-overtime-reimbursement/](../2026-12-02-work-overtime-reimbursement/).

## What was built

| Feature | What changed |
|---|---|
| Company doctor role | Already shipped in munaxa-identity#66 and munaxa-work#103 (ADR-0085), merged earlier the same day. |
| Attach a document | Employees attach a PDF, JPEG or PNG (max 5 MB) when asking for leave, on the employee portal and in the mobile app. Leave stores it in PostgreSQL under tenant row-level security and checks the type from the file's first bytes. The file is uploaded first and claimed once by the request. |
| Who opens it | The employee, the direct manager (any direct report's request, even with a doctor step), HR (register) and the company doctor while the request waits on the doctor. **Owner decision, 2 Dec 21:13 Amman: "Doctor and direct manager and hr can open the attachment"**, which reverses the M-3 fix below (recorded in ADR-0086). |
| Hourly leave | Types counted in hours are asked for with a from and to time, on the portal and in the app. |
| HR creates leave types | One form on Leave setup asks for: name, days or hours, whether a document is needed (never, always, or beyond 1, 2 or 3 days) and the ordered approval steps (manager, HR officer, company doctor). Saving creates the type and its rule, publishes both and applies them to the whole company. |

## Tests

| Check | Result |
|---|---|
| Leave tests, with PostgreSQL | 114 |
| API tests | 1396 |
| Admin tests | 934 |
| Employee portal tests | 24 |
| Manager portal tests | 17 |
| Mobile | Analyze clean, 67 tests |
| Repo checks | Typecheck, lint, standards, localization, architecture and migration drift all pass. OpenAPI regenerated. |

**Local end-to-end run (browser):**
1. HR (Mona) created "Hourly permission" (hours; manager, then HR) and "Maternity leave" (days, document always, HR only).
2. The employee (Hiba) asked for 2 hours.
3. Maternity leave without a document was refused ("needs supporting evidence"). A fake PDF was refused ("must be a PDF, JPEG or PNG").
4. With a real PDF the request was sent, and the employee opened it.
5. The HR officer opened the file from the request page. The company doctor opened a sick note from her queue.

**API checks:**
- A made-up bearer token with a file gets 401 before the file is read.
- A declared 6 MB body gets 413.
- The sixth waiting upload gets `attachment_limit_reached`.
- The removed manager door gets 404.

## Security review

The review was independent and done in another thread. Its details are on PR reviews 6155867172 and 6155962683.

**First pass:** 0 Critical, 0 High, 3 Medium, 4 Low.

| Finding | Problem | Fix |
|---|---|---|
| M-1 | The body was buffered before authentication. | The route now reads it after authentication, rate limits and guards, at most 8 at once. |
| M-2 | There was no limit on unclaimed uploads. | At most 5 waiting per person, and unclaimed files are deleted after 24 hours. |
| M-3 | Managers could read sick notes. | The manager's door was removed, then restored on the owner's decision (21:13 Amman). Accepted by the owner. |

**Re-review:** 0 Critical, 0 High, 0 Medium.
- The new lows N-1 and N-2 are fixed: a dropped or slow upload now frees its slot (60 s timeout).
- These lows are open and accepted:
  - N-3: the bytes are read before the permission check (bounded).
  - L-1: HR opens every document.
  - L-3: no malware scan.
  - L-4: the portal's 6 MB server-action limit applies to every action.

## Open

- **Owner decision, taken:** the direct manager opens documents (see above).
- **To deploy:** Work re-pin plus the migration `20261202170000_leave_request_attachment`, and a new mobile APK. This needs the owner's go-ahead when Testing starts.
- **Still to do from the same day's new-customer test:** the mobile employee test (check in, leave, change password, employee-number sign-in) and the remaining low issues (E1, E3, E10 to E12, E17, raw ids on the payroll run page, the "basic" code on the payslip, and review lows L-4 and L-5 from #103).
