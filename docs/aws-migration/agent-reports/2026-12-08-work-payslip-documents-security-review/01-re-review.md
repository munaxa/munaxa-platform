# Re-review: munaxa-work#131 at `00f1ebf`

- Date: 8 December 2026
- Change reviewed: `95bdde1..00f1ebf` (8 files)

## Result: 0 Critical, 0 High, 0 Medium, 0 Low open

| Finding | Status | Evidence |
|---|---|---|
| L-1 logo upload reads the body before the permission check | **Fixed** | `upload` first asks `payroll.may-change-company-logo` (handler permission `payroll.manage`, no HTTP route of its own) and only then calls `logoBytesOf`. A caller without the right is refused before taking an upload slot. Test in `payroll-payslip-document.test.ts`. Only people who may change the logo can still use the two slots, which is acceptable. |
| L-2 pay audit hides failed approval reads | **Fixed** | Chains are read with `apiOutcome`: 404 means no chain, any other failure is `'failed'`. A failed read prints "Could not be read" in the row and adds a "some could not be read" note to the sheet heading; names are taken only from chains that were read. |

Info I-1 to I-5 from [00](00-review.md) stay as recorded. Merge of work#131 is for the building thread once its CI is green; the reviewer does not merge it.
