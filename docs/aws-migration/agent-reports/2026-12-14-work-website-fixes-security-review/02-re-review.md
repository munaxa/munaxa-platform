# Re-review 02: work#165 at d529aeb

Date: 14 Dec 2026.

- **L-3 fixed [V].** `loadStructure` now returns `employmentsComplete`. It is false when any page
  read failed, when there is no total (no right to read), or when fewer employments were read than
  the total. `unitInUse`, `positionInUse` and `entityInUse` then treat everything as in use, so no
  Delete is offered. Tests are in `organization/structure-delete.test.ts`. Levels are checked against
  units only, which doesn't depend on employments.
- The Home "Today at work" card change in the same commit is layout and links only. It adds no reads,
  and its links go to fixed paths with the language.

**Final status for work#165: 0 open Critical/High/Medium/Low.** Info I-1 to I-7 stand as written
(I-3 is an owner call: a deleted type's rule still accrues and counts at end of service). Reviewer
did not merge work#165.
