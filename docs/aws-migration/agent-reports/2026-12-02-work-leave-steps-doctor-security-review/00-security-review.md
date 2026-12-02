# Security review: Work leave approval steps and the company doctor role

**Date** 2 Dec 2026 · **Thread** "Review Work leave steps and doctor role security" · **Type** read-only independent review, nothing deployed, Testing off.

**Reviewed:** munaxa-work#103 head `62f4843` (ADR-0085: leave approved in ordered steps, permission `leave.approve-medical`, company doctor queue and decision endpoints, HR queue, rejected requests free their days plus a backfill migration) and munaxa-identity#66 head `ccbdb4b` (new privileged role `work-company-doctor` with only `work:leave:approve-medical`; `work-hr-officer` gains `work:leave:approve`). Requested by the thread "Make Munaxa Work usable for every role".

**Method:** read the full diff of both PRs and the surrounding Leave code (decision rules, team door, amendment, cancellation, notifications, admin pages). **[U]** Tests were not run here: the repository's private package registry needs a token this session does not hold. CI was in progress at review time.

## Result: 0 Critical, 0 High, 2 Medium, 5 Low

PR reviews: [work#103 review](https://github.com/munaxa/munaxa-work/pull/103#pullrequestreview-6153405806), [identity#66 review](https://github.com/munaxa/munaxa-identity/pull/66#pullrequestreview-6153406127). Findings were sent to the building thread to fix.

## Questions asked, and answers

| Question | Answer |
| --- | --- |
| Can the doctor see or decide anything beyond requests whose rule names a doctor step? | **No [V by reading].** The decision door answers 404 unless the request names `company_doctor`, and decides with `step: 'company_doctor'` set on the server. The queue lists only pending requests whose current step is the doctor's. The doctor role holds no `leave.read`, and the admin page hides the register from a doctor-only user. |
| Cross-company? | **No.** All reads and writes go through the tenant-scoped unit of work on tables under FORCE row-level security; Leave has no wider path. |
| Can a step be skipped or taken out of turn? | **Not through any door [V by reading]:** each door sets its own step (team screen `line_manager`, register `hr` overriding any body value, doctor `company_doctor`), `inTurn` refuses any other step, and a call with no step is refused on a stepped request. Request updates use `expectedVersion`, so two racing deciders cannot both land. **But** existing rules get no steps (M-2), so the order applies only once HR sets steps. |
| Can HR or the manager decide on the doctor's turn? | **No.** Their doors carry `hr` / `line_manager` and are refused while `company_doctor` is waiting. |
| Health data exposure | The doctor sees the employee's note, leave type, dates, name and employee number, as intended. Their comment and the employee's note also reach the manager and HR (L-3). Notification emails carry no request content. |
| Migration safety | **Safe.** New `text[] not null default '{}'` columns and check constraints that every existing row meets; the rejected-days release lifts and restores FORCE RLS inside one `do` block (same pattern as `20261130170000`) and touches only undeleted days of rejected requests. It does not give existing rules any steps (M-2). |
| Identity role | `work-company-doctor` holds only `work:leave:approve-medical`, is privileged (second factor at sign-in), and the permission is MFA-sensitive. Both HR roles exclude it, and a test pins that. Merge identity#66 after work#103. |

## Medium

**M-1 An employee can approve their own leave at the HR or doctor step when somebody else raised it for them.** The decision rule compares the decider only with `requestedBy`. HR can raise leave on behalf of an employee (`leave.request`). If HR officer A raises leave for HR officer B, B can approve it at the HR step (alone, on a count-only rule). The doctor's own sick leave raised by HR is in the doctor's own queue and can be approved there. Newly reachable because the HR officer gains `leave.approve` and the doctor role is new. **Fix [R]:** refuse when `request.employmentId` is the caller's own employment (as the existing `isOwn` check does), and leave the caller's own requests out of both queues.

**M-2 Existing leave rules get no steps, so the order is not enforced yet, while the HR officer now approves.** The migration defaults every rule and request to no steps (count-only). On those rules the HR officer can approve any request on their own, sick leave included, without the manager, and there is no doctor step until HR edits each rule. "Manager then HR" is only the admin form's default; the API accepts a rule with no steps. **Fix [R]:** give existing published rules the owner's default route (direct manager, then HR officer) by migration or setup step before Testing, and use it in the API when no steps are sent, or get the owner's confirmation that existing rules stay count-only **[O if kept]**.

## Low

- **L-1 Queues can miss requests.** The queue reads the newest 200 pending requests of the company and filters in memory, so older requests waiting on the doctor or HR drop out once more than 200 are pending. Filter by step in SQL, or page.
- **L-2 The doctor step can be put on any leave type**, which would route notes on, for example, annual leave to the doctor. Allow it only on medical leave types, or warn.
- **L-3 Health text reaches the manager and HR.** The doctor's comment is shown in the approval chain to the manager, HR and the employee; the employee's sick-leave note stays visible to the manager and HR as before. Add a hint not to write a diagnosis; consider hiding the note from the manager on requests with a doctor step.
- **L-4 Stuck requests.** If one person holds two steps of the same request (for example the doctor is also the line manager), the second step is refused as already decided and nobody else can take it.
- **L-5 Rejected amendment (pre-existing, slightly widened).** The approved original's days are released when an amendment is raised and are not re-blocked if it is rejected. Now the amendment's own days are freed too, so the approved dates can be asked for again.

Nit: the doctor's door answers `not_your_approval_step` with the waiting step for any request that names a doctor step, even after the doctor's turn. A 404 there would say less.

## Status

Findings sent to the building thread for fixing; a re-review follows when it posts a new head. Nothing deployed.
