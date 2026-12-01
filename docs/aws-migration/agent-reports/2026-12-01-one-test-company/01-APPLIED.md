# One test company: applied (1 Dec 2026)

- 09:13 UTC owner: "Stop the test now and update all once". Testing down at ~09:20 UTC (run
  46614453153, H-20 schedules removed) by the "Bring Testing up for owner testing" thread.
- munaxa-platform#268 merged 09:48 UTC (`66d8e31`): School on munaxa-group, Identity 02e8463, Work
  api/admin a01a663, School api/admin 7106ec9; 11 task definitions declared.
- Apply run 46620300574: plan matched the declaration, owner approved, apply succeeded (~10:20 UTC).
  **[V]**
- Up run 46625985466 (~10:35 UTC), owner DNS step 11:10 UTC, 10 services running, 9 targets healthy.
- 11:12 UTC school-provision (revision 5, task d8997818, exit 0); its one-run secret was created
  for the run and then deleted without recovery:

```
Done:
  - school "munaxa-demo" exists (ACTIVE), left as it is
  - administrator exists: forget its previous Munaxa account, the next sign-in connects the one in the school's organisation
  - Munaxa invitation for the administrator: exists
```

"exists" confirms Identity was reachable and the owner is already a member of munaxa-group. The
owner's next School sign-in connects their munaxa-group account. Control: customer "Munaxa Test"
holds Docs, Work and School, each with an active subscription (file 00, Part 1).

Next (other threads): the Work demo company load into munaxa-group; the Microsoft/Google sign-in
connection to munaxa-group; School colour #063F47 ("Make abyssal teal School's main colour").
