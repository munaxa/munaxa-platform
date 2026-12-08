# Security review: payslip documents, company logo, tax certificate, pay audit (munaxa-work#131)

- Date: 8 December 2026
- Reviewer: independent review thread "Review payroll journal security" (read-only; does not merge work#131)
- Target: [munaxa-work#131](https://github.com/munaxa/munaxa-work/pull/131) at `95bdde1`, payroll batch 4 (migration `20261208140000_payroll_company_logo`)
- Method: static reading of the diff (69 files: API, admin, employee portal, mobile) and the code it calls. Tests not run here.

## Verdict

**0 Critical, 0 High, 0 Medium, 2 Low, 5 Info.** Lows handed to the building thread ("Check what payroll still needs in Work").

## What holds

| Area | Result |
|---|---|
| Logo upload `POST /payroll/company-logo` | `payroll.manage` (salary-bearing). PNG or JPEG only, declared type and first bytes must agree, SVG refused, at most 512 KB (stream reader stops at the limit, 30 s timeout), plus a DB check on type, size and `octet_length`. One row per tenant, tenant-filtered SQL, `app_protect_table`. See L-1 for the order of checks. |
| Logo reads | `GET /payroll/company-logo` needs `payroll.read`; `GET /me/payroll/company-logo` needs `payroll.read-own` (the logo is not personal data). Admin and portal proxies pass only allowed image types with `nosniff`, `default-src 'none'; sandbox`, `no-store` and `no-referrer`. |
| Own payslip document `GET /me/payroll/payslips/:id/document` | `payroll.read-own`; reuses the existing own-payslip read, which decides ownership and that the run is finalized; the employment comes from the session, not the request. Portal print page checks the id is a UUID before calling. |
| Staff payslip document `GET /payroll/results/:id/document` | `payroll.read-result` (salary role needed). |
| `PayslipHeaderSource` service grant | Scoped with `runWithServiceGrant` to one closure that sends only fixed queries through `Asking` (which cannot send commands). The employment id comes from the payroll result, never from the caller. Only the printed fields (number, name, hire date, department, position, site or remote, attended days, company name, pay item names) leave it; list answers (units, work-site rules, legal entities) stay on the server. A failed read leaves a field blank. See I-1. |
| Tax certificate page | Figures come from the same payroll reads as the tax reports (salary role), finalized runs only, per currency. |
| Pay audit Excel | Admin gate `payroll.export`; compensation and approval reads each go through their own permission as the reader; no pay amounts or identifiers in the file. See L-2. |
| Mobile PDF | Built on the phone from the own-payslip answer and handed to the system print/save sheet; the app stores no copy; the logo is fetched with the same signed-in client. |

## Findings

### L-1 (Low) Logo upload reads the body before checking the permission

In `PayslipDocumentController.upload`, `await logoBytesOf(request)` runs before `dispatcher.send`, which is where `payroll.manage` is checked. The reader allows two uploads at once for the whole process. Any signed-in person, an employee included, can keep both slots busy with two slow uploads (up to 30 s each, repeated), so the payroll administrator's real upload gets 429. Availability only; nothing is stored without `payroll.manage`.

Fix suggested: check `payroll.manage` before reading the body, and/or keep the slot count per person.

### L-2 (Low) Pay audit hides failed approval reads

The pay audit makes one approval-chain call per pay change through `may`, which turns any failure, including a 429 from the per-person limit of 1,000 calls a minute, into "no decisions" with no cut note. In an audit file that reads as "nobody approved this change".

Fix suggested: count failed chain reads and mark the file cut, or write "could not read" in the row; a bulk chain read if volumes grow.

### Info

- I-1 The service grant includes `attendance.policy.manage` only because the work-site list is published behind it. It cannot be used for writes through `Asking`, but a read permission on that list would be tighter.
- I-2 Each payslip document lists up to 10 pages of units and every work-site rule to print one person's details; fine now, slow for large tenants.
- I-3 The tax certificate page loads the whole company's year of payroll results to show one person.
- I-4 The phone's print sheet may write a temporary file, as any OS print does.
- I-5 The pay audit reads compensation adjustments for all time and filters to the chosen dates in the admin.
