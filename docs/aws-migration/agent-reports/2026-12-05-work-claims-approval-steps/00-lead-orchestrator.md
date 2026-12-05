# Work: overtime and reimbursement approve like leave, and open like leave in the app

**Date** 5 Dec 2026 · **Thread** "Add approval steps to claims and overtime" · **PR** munaxa-work#116 MERGED `4f6e554`

## Owner ask
Tamer, 5 Dec 2026 18:38 UTC: "Reimbursement and overtime should have also workflow approval that can
be set like leaves, and in the app should be like leaves when press on it."

## Finding [V]
The approval setting already existed. Each claim type names its approval steps in order (Direct
manager, HR officer, or both in either order). HR sets them on the admin page **Leave → Overtime and
reimbursement → Claim types → "Change who approves"** (ADR-0087, munaxa-work#105, 2 Dec). A claim
copies its type's steps when it is made, as a leave request copies its rule's (ADR-0085). No server
rule needed to change.

## What was built (munaxa-work#116) [V]
**Work app, Arabic and English**
- Tapping an overtime or reimbursement claim opens a detail sheet like leave: day, times or amount,
  project, note, "Document attached", then **Approvals** with each step in order and its answer and
  day (or "Waiting for a decision", "Not yet", "Not needed"), the approver's note, and **Take it back**
  while it waits. Leave and claims share one `ApprovalSteps` widget.
- Each claim row says who it waits for ("Waiting for HR" or the manager's name).
- **My team**: direct reports' claims on the manager's own step are listed under "Waiting for you"
  with Approve and Decline (existing `POST /my-team/leave/claims/:id/decision`); tapping opens the
  claim read-only. Home's approvals count includes them. This is where the push "A claim is waiting
  for your approval" (munaxa-work#113) leads.

**Admin**: HR's claims list shows where each step of each claim stands.

No permission, role, route or database change. ADR-0087 gets a consequence line.

## Notifications [V]
munaxa-work#113 (merged) already pushes on claim submitted, step approved, approved and rejected,
by the step now waiting, so claim steps notify the same way as leave steps.

## Checks [V]
`flutter analyze` clean, `flutter test` 82 passed (new: claim detail with steps and note, declined
claim without take-back, manager answers a team claim). CI green on the merged head. The Mobile
job's first run failed only at the APK build on a Maven Central HTTP 429 (tests had passed); re-run.

## Security review [V]
Independent review munaxa-platform#358
(`2026-12-05-work-claims-approval-security-review/`): 0 Critical, 0 High, 0 Medium, 0 Low, 3 Info.
I-1 [O]: if HR is ordered before the manager, the manager reads HR's note on the claim (owner may
accept, or a later allow-list). I-2: lists stop at 200. I-3: the state filter is not validated
(harmless).

## Deployment
Not deployed by this thread. Testing was shut down for the day by the owner (5 Dec 20:00 UTC); the
next Testing start picks up Work main, which includes this change. New Testing APK is published by
`mobile-testing-apk.yml` on the merge.
