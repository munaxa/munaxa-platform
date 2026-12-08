# Re-review: Work bank transfer list fixes (munaxa-work `026907b`)

- Date: 8 Dec 2026
- Result: **0 open.** L-1 and L-2 are fixed. I-1 (no existence check on the employment) is left as it is.

## L-1 Account holder and bank name: fixed

- **In the app.** `payeeNameProblem` (`packages/modules/payroll/src/domain/iban.ts`) refuses any `\p{Cc}` or `\p{Cf}` character and a leading `=`, `+`, `-` or `@` after trimming. The record use case and the admin form both use it.
- **In the database.**
  - `payroll_bank_account_names_plain` refuses the dangerous characters in both fields: C0 and C1 controls, soft hyphen, the Arabic letter mark, zero-width and directional marks, the bidi embeddings and overrides, the word joiner and invisible operators, and the BOM. The app also refuses every other format character.
  - `payroll_bank_account_names_no_formula` refuses a leading `= + - @`.
- **Tests** cover the domain rule, the use case and an API 400.

## L-2 Who recorded a changed account: fixed

- Finalize now also copies the account's `recorded_by` and `recorded_at` onto the payment instruction, in the new columns `payee_account_recorded_by` and `payee_account_recorded_at`.
- Because they are copied in the same finalize transaction as the IBAN, they describe exactly the account that the run pays.
- The view exposes them, and the "To check" sheet adds "Account recorded by" (as a name) and "Account recorded on".
- So the approver who releases the payment (`payroll.payment`) can see whose change a changed account was, without needing `payroll.manage`.

Follow-up `453c2bf` only moves the admin form checks into a helper to stay within the lint complexity limit. The checks and their order are unchanged, so the result still holds at that head.

The reviewer does not merge munaxa-work#133.
