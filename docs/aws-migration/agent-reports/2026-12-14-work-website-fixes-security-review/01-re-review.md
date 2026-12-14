# Re-review 01: work#165 at 79a5c43 (and 13adef6)

Date: 14 Dec 2026. Static review of the builder's fix commits.

## Fixed [V]

- **L-1 fixed (79a5c43).** `openTypeThen` (now `retired-type.ts`) skips the retired check when the
  plan carries a `requestId`. Only `replanStored` passes one (stored requests, at sending and at each
  approval), so a request made before the delete can still be sent and approved. New requests on a
  deleted type are still refused. New test approves a request raised before the delete.
- **L-2 fixed (79a5c43).** The usual setup now also finishes a half-made start: it adds the missing
  usual types while every existing type has a usual code, and unmarks the tenant on any refusal so the
  next visit tries again. A company's own type stops it, and a deleted (retired) usual type is not
  made again. Two new tests.
- **Owner rule (every Delete asks first) applied in 13adef6.** `shell/confirm-delete.tsx` is a
  native `<dialog>` with hidden record/version/back fields. Every write still goes to the API as the
  signed-in person.

## New in 13adef6

### L-3 Company structure Delete is offered when "in use" can't be told

Deletes for departments, positions, levels and legal entities (13adef6) call the existing close and
retire endpoints. The page offers Delete only when nothing uses the item, but that check counts people
from `everyEmployment`, which reads at most 500 employments and returns nothing when the read fails or
the viewer may not read employments. The API does not refuse closing a department that still has
people, child units or positions. So in a company over 500 people, or after a failed read, a
department that still has staff can be closed, and their assignments point at a closed unit. Needs
`organization.unit.manage` / `position.manage` (same as before). **Fix [R]:** treat an item as in use
when the employment read failed or was cut short; a server-side refusal would be better. Sent to the
builder.

### Info

- **I-5** Holders of `attendance.policy.manage` now reach `/organization` for the Work sites view. The
  other structure reads stay API-checked, and the Delete buttons check the organization grants.
- **I-6** `/attendance/work-sites` redirects to a fixed `/organization?view=sites` path and passes on
  only `lang`, `edit` and `rulesPage` (no open redirect).
- **I-7** The usual setup retries on every visit while a refusal persists, which costs a few API calls
  per page until it succeeds. Acceptable.

## Status

0 open Critical/High/Medium. L-3 open with the builder. Reviewer does not merge work#165.
