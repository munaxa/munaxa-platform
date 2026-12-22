# Re-check of the two Lows (munaxa-work#194 at fe11e36)

- Date: 22 Dec 2026
- Re-checked: commit `fe11e36` on `claude/project-thread-4zz7gy` (latest main merged in), diff
  against `b96787c` read in full for the two admin files.
- Result: **L-1 fixed, L-2 fixed. 0 Critical, 0 High, 0 Medium, 0 Low open.** The four Info notes
  stay as written in [00](00-security-review.md).

## L-1 Identity panel half-save: fixed [V]

`personal-identity.tsx` (`OriginFields`) now renders the nationality field only with
`people.nationality.manage` and the national number only with `people.identifier.manage`.
Without the field, `saveIdentity` sends no nationality step (`changed` sees no value) and
`identifierSteps` returns no step (no new value, no expiry). A hand-made form that adds the fields
back is still refused by the API, as before. Covered by a new case in `personal-tab.test.tsx`.

## L-2 Withdraw before record: fixed [V]

`identifierSteps` now records the new primary number first and only then withdraws the old one.
The withdrawal re-reads the person's profile as the signed-in reader and uses the version People
holds after the demotion. If the record is refused, the run stops and the old number stays in
force. If the old id is not found on this person's profile, nothing is withdrawn, so a tampered
identifier id from another person can no longer be withdrawn through this form either. Worst case
left: if the re-read fails, the old number stays (demoted, not primary) next to the new one, which
loses nothing. Covered by the new `personal-actions.test.ts` (order, refused record, re-read
version).

The building thread reports admin tests (1,266), tsc, eslint, check-standards and
check-dependencies passing; not re-run here.
