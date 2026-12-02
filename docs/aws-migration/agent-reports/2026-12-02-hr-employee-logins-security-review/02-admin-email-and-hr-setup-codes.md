# Addendum 2: administrator emails, and HR gives setup codes

**Date:** 2 Dec 2026 · read-only · nothing deployed, Testing stays off

| Pull request | Head reviewed |
| --- | --- |
| munaxa/munaxa-identity#65 | `26f357f` |
| munaxa/munaxa-work#100 | `73b3711` |

Owner decisions of 2 Dec 2026 built here: "Email admins on every HR login" (the answer to R-1) and "HR gives the code, admins emailed" (reverses the administrator-only setup code; the old M-1, HR resetting an in-use no-email employee's password, is **accepted by the owner** with the email as the guard).

## Result

**0 Critical, 0 High, 0 Medium. R-1 closed by the owner's chosen guard. 3 Lows.** [V] = read in the code at these heads.

### The notice cannot be skipped by the HR officer [V]

- `add()` wraps every add path (new address, existing unused invitation, no-email login) and emails when the outcome is `ok` and the caller's scope is `employee-login`. The scope comes from the caller's grants at the time of the call (`caller()`), not from anything in the request, and an HR officer cannot get scope `administer` without the administration grant.
- The setup code emails after every code an employee-login caller is given. A code is only returned after the notice call (awaited), so a code without an attempted notice is not possible.
- Recipients are every active account holding an unscoped, unexpired role with the administration grant (`administratorsOf`), caller excluded. HR cannot change who administers (role routes stay `administrator()`).
- A login HR adds and Work then undoes still triggers the email. That is over-reporting, which is fine.

### The notice cannot be spoofed or used for injection [V]

- `job` is set by Work to the real employment number after the spread of the caller's input (`...input, job: employeeNumber`), so a caller-typed `job` is overwritten. Identity also checks it against `^[\p{L}\p{N} ._/-]{1,40}$`. That allows no `<`, no line breaks, no bidi controls, no URL characters.
- `by` is the caller's own identifier from the directory, plus their stored name. Login names go through `displayNameOf`, which refuses control characters and caps the length at 200. Every paragraph, the subject and the other-language line go through `escape()` in `render()`, and the notice has no link or code.

### Nothing else widened [V]

- The narrow scope's setup code needs the same token, second factor and spent fresh confirmation. `mayGive()` reads grants fresh and requires `withinScope(..., { holdsEmployeeRole: true })`, so the account holds `work-employee` and nothing else in the organisation. `madeBy` (Work-made only), the "no email" check, `twoStep.privileged` (privileged or demoted in the last 30 days), "never oneself" and the 100-a-day limit are unchanged.
- `PUT .../employee-number` is still refused for any scope but `administer`. The Work "use employment number" route still needs `identity.membership.manage`. The two-step reset and the role routes are unchanged. The H-1 check (address must be on the HR record) is still in force, now inside `requireEmailOnRecord`.

## Lows

- **N-1:** if email is not configured or every send fails, the only trace is an `info` or `warn` log line (`told: 0`). Add `alert: true` when `told < administrators` (or `told === 0` with administrators present), so an HR login nobody was told about is visible to operators.
- **N-2:** the login's name in the notice is the name the HR officer typed in the form, not the HR record's name. The address or number is always shown next to it, so a mismatch is visible, but a careless reader may trust the name. Consider having Work send the person's recorded name, or labelling it "name given".
- **N-3 (accepted by owner):** an in-use employee whose password HR resets with a code is not told. They have no email by definition, and their sessions end. The administrators' email is the guard.
