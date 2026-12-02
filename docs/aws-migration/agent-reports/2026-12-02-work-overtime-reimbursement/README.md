# Work: overtime and reimbursement claims, approval only (2 Dec 2026)

**Owner ask (2 Dec, 18:17 UTC, with two screenshots from another HR app):** "Under requests we should
have along side with hourly leaves and leaves, overtime, reimbursement". At 18:24 UTC more screenshots
followed, showing example expense and overtime types. They were used for ideas only: Munaxa's own
design, no code or assets copied.

**Owner decision on the card:** **"No, approval only for now"**. An approved claim is not paid by
payroll automatically. HR adds it to pay by hand, and every screen says so.

**Result:**
- munaxa-work#105 (ADR-0087) **MERGED `622d81f`**.
- munaxa-identity#67 **MERGED `ca6c973`**: the HR officer role text now names claims.

It was built, tested on the local stack and security-reviewed: 0 Critical, 0 High, 0 Medium. Nothing
was deployed. Testing stays off until the owner says start.

## What was built

| Part | What changed |
|---|---|
| Overtime claim | Day, from and to time (end after start, at most 16 hours), type, project, reason, optional document. |
| Reimbursement | Type, day, amount (more than zero, at most 1,000,000, with the currency's own decimals, default JOD), receipt, note. |
| Dates | No future dates, and none older than 366 days. |
| Who approves | Each claim type names its steps in order: direct manager and/or HR officer. The default is manager, then HR. A claim keeps the steps it was made with. Nobody decides their own claim (the database also refuses it) or decides one claim twice. |
| Receipts | Same upload flow as leave documents (ADR-0086). The employee, the direct manager and HR open it. Anyone else gets "not found". |
| Claim types | HR adds the usual set in one click: three overtime types (working day, rest day, public holiday) and five expense types (business travel, hospitality, vehicle fuel, vehicle maintenance, relocation and travel home). HR can also add their own, change the steps or the document rule, or switch a type off. |
| Screens | Employee portal: Overtime, Reimbursement and My claims, with "take back" while waiting. Manager portal: team claims with Approve or Reject and the receipt. Admin: new page Leave > Overtime and reimbursement, with HR's queue, recent claims and the claim types. Mobile app: two buttons on the Leave tab, both forms, and My claims. |
| Database | Migration `20261202190000_leave_claims`. New tables `leave_claim_type`, `leave_claim` and `leave_claim_decision`, under row-level security. The attachment table gains `leave_claim_id`: a file belongs to one leave request or one claim. |

## Tests

| Check | Result |
|---|---|
| Leave tests, with PostgreSQL | 125 |
| API | 1396 |
| Admin | 938 |
| Employee portal | 24 |
| Manager portal | 17 |
| Mobile | Analyze clean, 69 tests |
| Repo checks | Standards, localization, architecture, dependencies and migration safety pass. OpenAPI regenerated. CI passed every check on the merged head (a duplicate run's Mobile build hit a Maven Central 429, not this change). |

**Local browser run:**
1. Hiba claimed overtime, and a fuel expense with a PDF receipt.
2. Khaled approved both from the team portal.
3. Omar approved both from the admin page.
4. Hiba, Khaled and Omar each downloaded the receipt: HTTP 200, application/pdf.

## Security review

The review was independent and done in another thread. Its report is
[2026-12-02-work-claims-security-review/](../2026-12-02-work-claims-security-review/), and the PR review is 6157242699.

**Result:** 0 Critical, 0 High, 0 Medium, 5 Low.

| Low | Status |
|---|---|
| L-1: the same overtime hours or receipt could be claimed twice | **Fixed** for overtime. Overlapping hours on the same day are refused while the first claim is waiting or approved. A repeated receipt hash is **not yet flagged**. |
| L-2: the HR officer now approves money, but its role text said "approves nothing else" | **Fixed:** the text now names claims (identity#67). **[O] Owner:** a separate claim-approval permission can be added if you want reimbursements approved by someone other than the HR officer. |
| L-3: the HR page lists only the newest 200 claims | Open: needs paging. |
| L-4: a claim is stuck if the employee has no manager, or one person holds both steps | Open: the same as leave L-4 from #103. |
| L-5: any three capital letters were accepted as a currency | **Fixed:** the code must be a real ISO 4217 currency. |

## Open

- **To deploy:** Work re-pin, plus the migrations `20261202170000_leave_request_attachment` and
  `20261202190000_leave_claims`, an Identity re-pin for the role text, and a new mobile APK. This needs
  the owner's go-ahead when Testing starts.
- **Follow-ups:** L-1 receipt hash, L-3 paging, L-4 stuck claims. Paying approved claims through payroll
  is a later owner decision.
