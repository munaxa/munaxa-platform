# Work: the usual leave types, day and hourly (5 Dec 2026)

**Owner asks (Tamer, 5 Dec 2026):** "Add these as leave types" (18:39 UTC, screenshots of another
HR app's leave list, ideas only), "Also add hourly leave request with attached types" (18:40 UTC)
and "The hourly leaves also follow the workflow" (19:01 UTC).

**Result:** munaxa-work#115 MERGED `b106c3a` [V]. CI green on the merged head [V].

## What was built

Leave setup (admin) has a new button, **Add the usual leave types**. It makes every missing type
the same way the existing one-form "New leave type" does: the type, its rule with ordered approval
steps and limits, both published, and the rule applied to the whole company from today, all as the
signed-in HR person. A type already there with the same code or the same English name is skipped,
so Munaxa Group keeps its existing "Annual leave" and "Sick leave".

No API, permission or database change. Leave still ships nothing seeded (by design); this is an
admin action over existing endpoints. Files: `apps/admin/src/leave/usual-leave-types.ts`
(catalogue + skip rule), `type-actions.ts` (`addUsualLeaveTypes`), `setup-forms.tsx`, locales.

| Type (English / Arabic) | Unit | Pay | Approval steps | Limits [E] |
|---|---|---|---|---|
| Annual leave / إجازة سنوية | days | paid | manager, HR | balance from "Give leave days" (14, 21 after 5 years, Art. 61) |
| Sick leave / إجازة مرضية | days | paid | doctor, manager, HR | 14 days a year (Art. 65), document after 1 day |
| Hospital sick leave / إجازة مرضية للعلاج في المستشفى | days | paid | doctor, manager, HR | 14 days a year (Art. 65), document always |
| Unpaid leave / إجازة بدون راتب | days | unpaid | manager, HR | none |
| Paternity leave / إجازة أبوة | days | paid | manager, HR | 3 days (Art. 66), document always |
| Hajj leave / إجازة الحج | days | paid | manager, HR | 14 days, after 60 months of service |
| Bereavement leave (first-degree relative) / إجازة وفاة قريب من الدرجة الأولى | days | paid | manager, HR | 3 days |
| Bereavement leave (second-degree relative) / إجازة وفاة قريب من الدرجة الثانية | days | paid | manager, HR | 2 days |
| Marriage leave / إجازة زواج | days | paid | manager, HR | 3 days, document always (company practice) |
| Official mission / مهمة رسمية | days | paid | manager, HR | none |
| Work from home / العمل من المنزل | days | paid | manager, HR | none |
| Personal leave (hours) / مغادرة شخصية (بالساعات) | hours | paid | manager, HR | 30 min minimum, 4 h a day, 8 h a month |
| Sick leave (hours) / مغادرة مرضية (بالساعات) | hours | paid | manager, HR | 30 min minimum, 4 h a day |
| Unpaid leave (hours) / مغادرة بدون راتب (بالساعات) | hours | unpaid | manager, HR | 30 min minimum |
| Business leave (hours) / مغادرة عمل (بالساعات) | hours | paid | manager, HR | 30 min minimum |

Hourly types follow the same ordered approval steps as day leave (owner 19:01 UTC); a test checks
it. The Work app now shows an hourly request's length in hours ("2 h 30 min") instead of a fraction
of a day, on the request card, detail, timeline and the manager's list (test in `formats_test.dart`).

## Decisions and flags

- **"Extra Hours" not added** [R]: overtime is already its own request (Overtime claim, ADR-0087);
  a leave type would record the same hours twice.
- Wording is Munaxa's own ("Unpaid leave", "Hospital sick leave", "Official mission", "Bereavement").
- The Jordan Labour Law limits are starting points written from knowledge of the law, not checked
  against the law text in this thread [U]. Every limit and step can be changed by HR with a new rule.
- Hajj "once in a working life" cannot be counted by a rule yet; HR checks it at the HR step.
- Sick and hospital sick leave start with the company doctor step (as the New leave type form does).
  A company without a doctor should change that rule's steps [O].
- Tests could not run in the thread's container (private `@munaxa` packages need a token it does not
  have); CI ran them: admin lint/typecheck/test/build, Mobile, standards all green [V].

## Testing

- Work publish run 47560747733 for `b106c3a` succeeded [V]. Testing deploy dispatched 19:50 UTC
  (run 47561816230, image-only change, allowed by the plan guard, owner decision of 3 Dec "automatic
  for app updates"); work-api, work-admin and work-demo-loader task definitions replaced, every
  Testing service stable 19:56 UTC [V]. No migration needed (no database change).
- The types were **not** loaded into Munaxa Group by this thread: that would need an operator MFA
  reset of the loader account, too long for the time left before Testing stopped (20:25 UTC).
  Owner step sent 19:57 UTC [O]: Leave, Leave setup, "Add the usual leave types" (one click, skips
  Annual and Sick that already exist).
