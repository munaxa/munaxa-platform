# Re-review at munaxa-work `948640d` (13 Dec 2026)

Commit: "Home review fixes: one workforce read, capped file reads, honest open positions and Coming up
(M-1, L-1, L-2)". Read from the diff `604785a..948640d`; tests not run by the reviewer (CI runs them).

- **M-1 fixed [V].** `loadHomeMore` reads the workforce once (`workforceFor`) and uses it for names,
  people counts, birthdays and coming dates. `occasionsIn` and `comingRows` take an optional shared
  `{ workforce, profiles }` (`PeopleRead`) and skip their own workforce and profile reads when given it.
  `sharedRead` reads no files at all above `HOME_PROFILE_LIMIT` (200) people. Establishment reads stop
  above `HOME_UNIT_LIMIT` (50) units (open positions left out). Worst case per Home visit is now about
  200 profile reads plus the paged lists and up to 50 unit reads, well under the 1,000 per minute
  per-person limit. The Excel reports keep their own full reads (unchanged).
- **L-1 fixed [V].** `openFrom` returns undefined when any unit read failed.
- **L-2 fixed [V].** `isPartial` is true when files were cut or skipped, no birth dates came back, or
  the coming-dates read was not complete; the panel then says "Some dates are not shown here" with a
  link to Reports.
- No new reads, permissions or data fields were added by the fix. Quick actions moved to
  `home/quick-actions.tsx` unchanged (permission-filtered links only).

**Result: 0 open Critical, High, Medium or Low.** Info I-1 to I-5 stay as notes. Reviewer did not merge
work#159.
