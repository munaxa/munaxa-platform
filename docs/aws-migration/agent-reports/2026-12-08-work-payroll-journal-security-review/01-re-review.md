# Re-review: munaxa-work#128 at `6f81355`

- Date: 8 December 2026
- Change reviewed: `2f82625..6f81355` (4 files: `payroll-group.ts`, `finalization.use-case.ts`, `payroll-outputs.ts`, `payroll-journal.test.ts`)

## Result: 0 Critical, 0 High, 0 Medium, 0 Low open

| Finding | Status | Evidence |
|---|---|---|
| L-1 account codes accept invisible, bidi and formula-leading characters | **Fixed** | `isAccountCode` now requires `/^[^\p{Cc}\p{Cf}]{1,64}$/u` and refuses a first character in `= + - @`. Checked on trimmed values for define and amend. Tests cover U+0085, U+009F, U+202E, U+2066, U+200B, U+FEFF, `=SUM(A1)`, `+61`, `-61`, `@61`, empty, 64/65 characters, and an Arabic code that stays allowed. |
| L-2 balance check documented but never run | **Fixed** | `generate()` calls `accountingBalances` on each result's lines and returns `accounting_unbalanced` (with `payrollResultId`) before the finalize handler inserts any accounting line, payment instruction or run update; the transaction writes nothing. Docstring updated. |

Info items I-1 to I-4 from [00](00-review.md) stay as recorded (no action needed). New cosmetic note: the old `isAccountCode` comment block was left above the new one in `payroll-group.ts`; harmless.

Merge of work#128 is for the building thread under the standing merge rule once its CI is green; the reviewer does not merge it.
