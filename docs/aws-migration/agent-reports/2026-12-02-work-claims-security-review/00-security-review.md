# Security review: Work overtime and reimbursement claims (munaxa-work#105)

**Date** 2 Dec 2026 · **Thread** "Review Work leave steps and doctor role security" · read-only independent review, nothing deployed, Testing off.

**Reviewed:** munaxa-work#105 head `92e0334` (ADR-0087): overtime and reimbursement claims, approval only, with no payroll link (owner's choice). New endpoints: `me/leave/claims*`, `my-team/leave/claims*` (direct reports only), `leave/claims*` and `leave/claim-types*` (HR). Requested by the thread "Make Munaxa Work usable for every role". [PR review](https://github.com/munaxa/munaxa-work/pull/105#pullrequestreview-6157242699).

**Out of scope:** the owner decided on 2 Dec (21:13 Amman) that the direct manager may open leave documents for any direct report, even with a doctor step. That is an owner decision, not a finding.

**Method:** I read the claims diff (domain, use cases, queries, controllers, DTOs, repositories, migration). **[U]** I did not run the tests: the private package registry needs a token.

## Result: 0 Critical, 0 High, 0 Medium, 5 Low

| Question | Answer |
| --- | --- |
| Decided in turn, never one's own (incl. DB) | **Yes.** Refused: a claim that is not pending, the requester, the requester's own employment, a second decision by one person, and a step out of turn. Each door sets its own step. In the database: `decided_by <> requested_by`, unique `(claim, sequence)`, versioned updates. |
| Who opens a receipt | The employee (own employment), the direct manager (current direct reports) and HR (`leave.read`). Anything else answers 404. An empty team means no claims, not all of them. Tenant-filtered, with forced RLS on all new tables. |
| Attachment owned by a request OR a claim | **Correct.** The claim, count and clean-up queries all also require `leave_claim_id is null`, so the 24 h clean-up never deletes a claim's receipt. A DB check allows at most one owner, and claiming is single-use (uploader, employment, once). |
| Amount and date validation | The date is real, not in the future and at most 366 days old. Overtime is one day, start before end, at most 16 h. The amount is positive, at most 1,000,000, within the currency's decimals. The DB checks match. |
| Migration `20261202190000_leave_claims` | **Safe.** New tables, plus a nullable column, an FK and a check on the attachment table that every existing row meets. |

## Low

- **L-1** The same overtime or the same receipt can be claimed twice, and paid twice by hand. Refuse overlapping overtime and flag a repeated receipt hash.
- **L-2 [O]** Claims reuse `leave.approve`, so the HR officer approves reimbursements up to 1,000,000; the role text says it approves nothing else. Payroll roles do not see claims.
- **L-3** HR's register shows only the 200 newest claims, with no paging.
- **L-4** A claim stays stuck when there is no direct manager, or when one person holds both steps.
- **L-5** Any three capital letters are accepted as a currency.

## Status

Clear to merge work#105 from a security point of view once CI passes. Lows sent to the building thread. Nothing deployed.
