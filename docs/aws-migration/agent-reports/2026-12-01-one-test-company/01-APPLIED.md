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

## Organisation prompts after the switch (owner report 11:16 UTC)

- **Work** (Identity's own sign-in page): an optional "Organisation" box, because
  `IDENTITY_DEFAULT_ORGANISATION` is empty in Testing. Left empty, Identity finds the account by
  address, then showed the organisation picker because the owner still had a linked membership in
  munaxa-test-school (account c5be2a81, no password, `linked_person_id` set; home account in
  munaxa-group, ae62eef5, password + MFA). **[V]** (read-only query, 11:20 UTC).
- Owner card 11:18 UTC "Yes, remove it": 11:24 UTC `operator-cli account-disable --organisation
  munaxa-test-school --account-id c5be2a81-... --reference one-test-company-2026-12-01 --apply`
  (task 34982004): disabled, 2 sessions and 2 refresh tokens revoked. The home account is unchanged.
- The optional box goes with `identity_default_organisation = "munaxa-group"` in nonprod.tfvars,
  added to the Work demo thread's identity apply (platform#272). The identity#53 review raised a Low
  finding: a default organisation sends a no-code School sign-in to the default. That is acceptable
  in Testing, where School is on munaxa-group too, and is never set for production.
- **Docs**: still has its own password login, which requires the Docs organisation
  (`munaxa-internal`). Moving it to Munaxa sign-in (ADR-0008) is the separate thread "Let Docs sign
  in with Munaxa".
