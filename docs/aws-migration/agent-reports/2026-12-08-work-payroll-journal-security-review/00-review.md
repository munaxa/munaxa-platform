# Security review: Work payroll journal, 2027 SSC ceiling, minimum wage (munaxa-work#128)

- Date: 8 December 2026
- Reviewer: independent review thread "Review payroll journal security" (read-only; does not merge work#128)
- Target: [munaxa-work#128](https://github.com/munaxa/munaxa-work/pull/128) at `2f82625` (branch `claude/project-thread-kbu14w`), batch 1 of the payroll accountant/legal items ([gap audit](../2026-12-08-work-payroll-accounting-legal-gaps/))
- Method: static reading of the full diff (47 files) and the code it calls (dispatcher, global ValidationPipe, salary rule, repository, migrations, report request parsing). Tests were not run locally (GitHub Packages needs a token here); CI at review time: Standards/Architecture/Localization and Product isolation passed, the build/test job was still running.

## Verdict

**0 Critical, 0 High, 0 Medium, 2 Low, 4 Info. Nothing blocks merge.** The two Lows were handed to the building thread ("Check what payroll still needs in Work").

## What was checked and holds

| Area | Result |
|---|---|
| `PATCH /api/v1/payroll/groups/:id/accounts` | Handler `payroll.amend-group` requires `payroll.manage`; `payroll.*` is salary-bearing, so the salary viewer role is also needed (ADR-0088). Group id is `ParseUUIDPipe`. The global `ValidationPipe` has `whitelist` + `forbidNonWhitelisted`, so the body cannot carry `commandName`, `active`, `paysSuspended`, `eligibilityRule` or `paymentMethodCode` through this route even though the controller spreads `...body` after `commandName`. Optimistic version check (`expectedVersion` >= 1, stale version refused by `updateRow`). Store filters by tenant and RLS applies. |
| Account code validation | Required codes trimmed and refused when empty or over 64; optional codes cleared by empty string and fall back. Checked in the domain for both define and amend. See L-1 for the character set. |
| Journal lines | Debits: gross (split by cost allocation, exact weighted `allocated`) + employer SSC (same split). Credits: SSC employee + employer, income tax + national contribution, other deductions, net. Balanced because the calculation asserts gross = sum(deduction lines) + net and the employer share appears once each side. Per-currency results keep currencies apart. Lines are immutable after insert (existing trigger) and keep the account code in force at finalize, so changing codes later does not rewrite history. `amount_minor >= 0` check stays. Older results are read by shape (employer rate present = SSC). See L-2. |
| Payroll journal Excel report | Admin gate `payroll.export`; lines come from `GET /payroll/runs/:id/accounting-output`, which requires `payroll.accounting`; both are salary-bearing, so no salary role means no file. Reads go as the signed-in user. `run` must be an identifier before it reaches the URL (and is `encodeURIComponent`ed). Writer uses inline strings only, so a code is never a formula inside the .xlsx. Sec-Fetch-Site guard from the #127 review applies to this route too. |
| Admin accounts form | Shown only with `payroll.manage`; server re-checks. Values rendered as React text. |
| Payslip review warnings | Rendered as React text from translation keys; unknown code shown as plain text. No HTML injection. |
| 2027 SSC ceiling (provisional) | Applied only for 2027 (`effectiveFrom/To`), status `unverified`, `provisional: true`; every SSC line gets review warning `ssc_ceiling_provisional`. Fails safe in the sense that it is visible to the approver; it does not claim to be the 2027 figure. |
| Minimum wage | Warning only (JOD 290, 2025-01-01 to 2027-12-31); never changes pay. |
| Migration `20261208100000` | Nullable `varchar(64)` columns on `payroll_group` and `varchar(32)` `line_purpose` on `payroll_accounting_line`. No backfill, no lock-heavy rewrite, no RLS or trigger change needed; the immutability trigger still covers the new column. |

## Findings

### L-1 (Low) Account codes accept invisible, bidi and formula-leading characters

`isAccountCode` (`packages/modules/payroll/src/domain/payroll-group.ts`) allows every code point >= U+0020 except U+007F. That includes C1 controls (U+0080 to U+009F), bidi and format characters (U+202A to U+202E, U+2066 to U+2069, U+200B to U+200F, U+FEFF) and a first character of `=`, `+`, `-` or `@`. The codes are written into the Arabic (right-to-left) Excel journal and then into accounting imports. A code can be made to look like a different account, and a formula-leading code becomes a live formula once the sheet is re-saved as CSV and opened again. Only a person with `payroll.manage` plus the salary role can set codes, so the risk is low.

Fix suggested: after trim, refuse Unicode categories Cc and Cf (for example `/^[^\p{Cc}\p{Cf}]{1,64}$/u`) and a first character in `= + - @`, with a test.

### L-2 (Low) The balance check is documented but never run

`accountingBalances` is only called from tests, though the docstring of `accountingFor` says it is asserted over the persisted rows (pre-existing on main, now more important with six purposes per result). The balance holds today by construction, but a bad pack value (for example a negative `employerContributionMinor`) would either produce an unbalanced journal or hit the `amount_minor >= 0` constraint as a 500.

Fix suggested: in `generate()` (finalization), refuse with `accounting_unbalanced` when `accountingBalances(lines)` is false for a result, plus a test.

### Info

- I-1 `PayrollGroupView` now includes the account codes. Readers already need salary-bearing payroll rights; no new exposure.
- I-2 A change to account codes is recorded only as `version` / `updated_by` / `updated_at` on the group; there is no history of old codes. The gap audit already lists an audit view.
- I-3 `BigInt(statutory.employerContributionMinor)` throws on a malformed stored value, giving a 500 (transaction rolled back) instead of a named refusal. Only the country pack writes the value.
- I-4 The minimum wage and provisional ceiling warnings reach the admin payslip through the statutory deduction lines. A person with no statutory line (pack not applied) would not show the warning. Functional, not security.

## Not in scope

Correctness of Jordanian figures (checked by the building thread with sources in the PR), batch 2 to 4 items, deployment (nothing deployed; Testing is off).
