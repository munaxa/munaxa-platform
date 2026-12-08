# Security review: overtime paid by payroll, untaken leave on leaving, end-of-service pay (munaxa-work#130)

- Date: 8 December 2026
- Reviewer: independent review thread "Review payroll journal security" (read-only; does not merge work#130)
- Target: [munaxa-work#130](https://github.com/munaxa/munaxa-work/pull/130) at `a109469`, batch 3 of the payroll accountant/legal items (ADR-0092, ADR-0093, ADR-0094; migration `20261208120000_payroll_overtime_base`)
- Method: static reading of the diff (69 files) and the code it calls (dispatcher, service grants, claim domain, leave policy resolution, Jordan pack). Tests not run here.

## Verdict

**0 Critical, 0 High, 0 Medium, 1 Low, 4 Info.** The Low was handed to the building thread ("Check what payroll still needs in Work").

## What holds

| Area | Result |
|---|---|
| `PATCH /api/v1/payroll/groups/:id/overtime` | Sends `payroll.amend-group`, which requires `payroll.manage`; salary-bearing, so the salary viewer role is needed too. Body is whitelisted (`expectedVersion` >= 1, `overtimeBase` `IsIn(['fixed_pay','basic'])`); the domain refuses unknown values and the migration adds a check constraint. Version check against stale writes. |
| Leavers on `leave.payroll-period` | No HTTP route dispatches this query. Only `PayrollLeaveSource` calls it, under the `payroll.calculate` service grant, and the leavers come from Employment's own `endDate` (`leaversOf`) in both capture and reconciliation. Leave also keeps only leavers that are in the same page of employments and whose end date is inside the period. No caller can ask for another person's balance through it. |
| Overtime facts | Approved claims only, tenant-filtered parameterised SQL. Claims need end > start and a daily cap; approved claims cannot be withdrawn or edited (withdraw only while pending). Day kind: a rest day or holiday from either the claim type or the working calendar wins; unknown days are paid at 125% and flagged for review. The digest includes each claim, so a change after calculation makes the run stale. |
| Overtime maths | `base × minutes × rate ÷ (30 × 8 × 60 × 10,000)`, integer BigInt, rounded once (half up). Base is either all fixed pay for work (reimbursements, overtime and end-of-service excluded) or basic only. |
| Untaken leave on leaving | Only service-band (Article 61 annual) or HR-marked encashable types; open balance at the end date minus days not yet earned; clamped at 0. Priced `base × minutes ÷ (30 × 480)`, rounded once. Included in Leave's digest. |
| End-of-service pay (Art. 32) | Only for SSC category `outside_ssc_other`, only in the period the job ends; `base × days ÷ 365`, rounded once; review warning. |
| End-of-service tax | Service split by the law's dates; empty ranges give 0 days; integer shares with the remainder in the later share; 9% on the taxable part; rule status checked. |
| Migration | One nullable `varchar(16)` column with a check constraint; no backfill or rewrite. |

## Findings

### L-1 (Low) Overtime approved after its period is finalized is never paid

`approvedOvertime` selects approved claims whose `work_date` falls inside the period being calculated. A claim worked on 28 November and approved on 3 December, after November's run was finalized, is never picked up by any later run, and nothing flags it. Labour Law Article 59 pay is then owed but missing, which is an integrity and legal risk rather than a data leak.

Fix suggested: pay approved claims that no result has paid yet (for example record the paying result on the claim, or select by approval time and "not yet paid"), or at least raise a review exception for approved claims whose work date is in an already finalized period.

### Info

- I-1 `MAX_CLAIMS` (20,000 per batch read) cuts silently; far above a realistic month, but a cut is not flagged.
- I-2 Setting the statutory profile category `outside_ssc_other` (`payroll.manage`) both stops Social Security and adds Article 32 pay. It relies on the review warning and on evidence kept on file, as the rule says.
- I-3 A second finalized run in the same period would add the leave payout and overtime again, as it would any other pay item. No new risk.
- I-4 Leave taken beyond what was earned is clamped to 0 on leaving (nothing is deducted). This is a policy choice for the owner, not a defect.

## Not in scope

Legal correctness of the Jordanian figures (sourced by the building thread in ADR-0092 to ADR-0094), batch 4, deployment (nothing deployed; Testing is off).
