# Security review: employees' IBANs and the bank transfer list (munaxa-work#133)

- Date: 8 Dec 2026
- Reviewed: munaxa-work#133 at `c39aa7e` (ADR-0096)
- Scope:
  - the new append-only table `payroll_bank_account` (migration `20261208180000`)
  - `GET`/`PUT /payroll/employments/:id/bank-account` (`payroll.manage`)
  - the IBAN and account holder copied onto payment instructions at finalize
  - the "prior" lateral join behind the first/same/changed flag
  - the admin bank account form and the Excel report `bank-transfer` (`payroll.payment`)
- Result: **0 Critical, 0 High, 0 Medium, 2 Low, 4 Info.** Fixes are handed to the building thread; the re-review follows in `01-re-review.md`. The reviewer does not merge work#133.

## Findings

### L-1 Account holder and bank name accept invisible, bidi and formula-leading text (Low)

The free-text fields refuse only code points below 32 and 127. They still accept:

- C1 controls (128-159)
- Unicode format characters: right-to-left overrides and zero-width characters
- a leading `=`, `+`, `-` or `@`

The account holder is what the approver compares with the employee's name on the "To check" sheet, and an override can make a different name look like the employee's. The list is also meant to be copied into a bank's own upload template, where a leading `=` can become a formula. This is the same class as #128 L-1.

Fix asked: refuse `\p{Cc}`/`\p{Cf}` and a leading `= + - @` in both fields, with tests and, if cheap, a database check.

### L-2 Whoever releases payment cannot see who changed an account (Low)

The list flags an IBAN that changed since the last paid run. That is the right signal, because a changed IBAN is the classic payroll fraud. But the payment side cannot follow it up:

- The person releasing payment holds `payroll.payment` (the approver role).
- Reading an account and its history (`GET .../bank-account`) needs `payroll.manage`, which the approver role does not hold.
- The list carries neither who recorded the account nor when.

So a preparer can change an IBAN, and the approver cannot tell whose change it was.

Fix asked: either put "recorded by" and "recorded at" of the account used on the To check sheet, or let `payroll.payment` read the account history read-only.

### Info

- I-1 `payroll.record-bank-account` does not check that the employment exists. A random UUID makes an orphan row, but only in the caller's own tenant.
- I-2 A changed account holder name with the same IBAN shows "same". This is acceptable because the money follows the IBAN.
- I-3 Data checks hold:
  - Tenant isolation: `tenant_id = $1` on every query, RLS through `app_protect_table`, and the prior join stays on `o.tenant_id = i.tenant_id`, counting only finalized, unreversed runs.
  - Immutability: an update/delete trigger and a unique `(tenant, employment, version)` index make every change a new version.
  - The ISO 13616 shape and Jordan's 30-character layout are checked in both the app and the database. The mod-97 check digits are checked in the app.
  - An instruction finalized while the employee had no account counts as a previous payment, so recording an account later shows "changed".
  - The IBAN is copied once, inside the finalize transaction.
  - The Excel writer uses inline strings only, so a cell is never a formula.
- I-4 Access holds:
  - All `payroll.*` permissions are salary-bearing, so nobody without the salary viewer role sees an IBAN.
  - The preparer roles hold `manage` and not `payment`; the approver roles hold `payment` and not `manage`.
  - The bank transfer report is listed under `payroll.payment`, and the API query behind it needs the same permission.
