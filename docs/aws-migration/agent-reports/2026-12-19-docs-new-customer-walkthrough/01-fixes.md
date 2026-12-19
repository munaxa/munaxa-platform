# 01 · Fixes and the approved new pieces (19 Dec 2026)

Follow-up to [00-lead-orchestrator.md](00-lead-orchestrator.md).

- **Owner pick (19 Dec, 11:02 UTC):** "Fix bugs and build all 3".
- **Owner decision on check-in (12:07 and 12:13 UTC):** strict same file name, plus the rest of the proposal.
- **Code:** [munaxa-docs#208](https://github.com/munaxa/munaxa-docs/pull/208), **merged** to main as `5b0dff4`.
- **Not deployed.** Testing stays off until the owner says start.

## Result

All 3 Critical and all 5 High findings are fixed except H-5 (set-up guidance), which the owner did not choose. The three approved new pieces and the stricter check-in are built and were tested in a browser on a local production build (PostgreSQL 16, Redis, an anti-virus stub).

| Finding | Fix |
| --- | --- |
| C-1 working roles see nothing | Author, Approver, Reader and Library manager read documents (view, download, print, history, library). Author also creates, edits, submits, checks out and checks in. Seed plus migration `20261219100000_working_role_defaults`. The permission check also accepts a grant given on a library or folder. |
| C-2 Documents page crash for authors | The configuration lists now need any one of configuration:view, document:create or document:edit. |
| C-3 dead end after Request changes / Reject | New **Reopen** action (optionally with a new file) and a "Changes requested" notification to the author, with the approver's words. |
| H-1 approvers typed as codes | New **pickers** for people, roles, departments and approval groups. Publishing a workflow refuses an approver that reaches nobody, and names it. |
| H-2 "Publish immediately" ignored | The document is now published on approval. "On the effective date" and "Manually" stay manual. |
| H-3 signed out every 15 min | The web app now refreshes the session. |
| H-4 page did not know the user | The workspace now carries the signed-in user, so Approve and Check in show on the document page. |
| M-1 vague error | The server's exact reason is now shown. |
| M-2 default approver unusable | The default approver is now the Approver role. Before, it was the author's manager, which nothing lets an administrator set. |
| M-3 "— —" and codes | Notifications now name the document "Title (NUMBER)", or the title alone before it has a number. "Asked because" is in words. Due dates read "Deadline: …". |
| M-4 Rejected tile 0, raw codes | The tile is now **Sent back** and counts both Rejected and Changes requested, and its list matches. The activity list is readable. |
| M-5 Users table unreadable | The columns now have proper widths. |
| M-9 empty folder text | The empty folder now has its own text and says how to upload. |
| L-1, L-2, L-4, L-5, L-7 | L-1: the code hint no longer claims a number part. L-2: "Set password for {name}". L-4: own Reject wording. L-5: the no-permission text. L-7: publishing a workflow version asks for confirmation. |

## New pieces

### 1. Library and folder access

Administration → Document libraries → row menu → **Access**. Folders have the same screen.

- **Open or closed:** an open library lets every role that reads documents in. A closed one lets in only the people listed on the screen.
- **Who:** roles, people or departments, each with Read, Add and edit, or No access.

Tested: closing "Quality management" and giving Authors "Add and edit" hid the documents from Approvers. Giving Approvers "Read" let them approve again.

### 2. Reopen

- Shown on a document that is in Changes requested or Rejected, together with the approver's words.
- Tested: author Reopen with a new file, then two approvals, then **Published R2** automatically.

### 3. Workflow approver pickers

- Tested: the old typo `qa-reviewerz` shows as "(not found)", and publishing it is refused with the reason.
- After picking "QA reviewers", the version publishes.

## Stricter check-in (owner decision)

- **Same file name:** the new file must have the same name as the current one (capital letters ignored). The upload screen refuses it before sending, and the server refuses it too: "Choose the file named “Welding procedure v3.pdf”, not “Other.pdf”."
- **Same content refused:** an identical file is refused ("This is the file you already have"). Docs compares the content's fingerprint, not its size.
- **Approval starts on check-in:** checking in sends the new version for approval straight away. If the document type has no workflow, it stays a draft with its Submit button.
- **"In approval" tag:** while it is being approved, the library shows "In approval" where "Checked out" was. On approval the new revision is published (tested: R3).
- **Reopen with a file:** the same name and content rules apply.

## Not done (open)

- M-6: while a change is in progress, the list shows the draft's status rather than "Published".
- M-7: a file stored with the scanner off is reused without a scan.
- M-8: a role change signs its holders out.
- L-6: date formats are mixed.
- H-5: set-up guidance on Home (not chosen).
- A closed library's **name** still shows in the libraries rail (its documents do not).
- Reopen is open to anyone who may edit the document, not only the original author.

## Tests

- API unit: 1145 passed. Web logic and a11y: 548 passed. i18n, contracts and domain: passed.
- CI on #208: all checks green before merge (integration, end-to-end, images, smoke). One search end-to-end test failed once and passed on its single re-run and in the twin run on the same commit.
- **Screenshot baselines:** this session cannot download CI artifacts (the network blocks the storage host). The new Home and Approvals baselines were taken from CI's own screenshots, printed into the job log by a temporary step that was removed in the next commit.

## Deviation from design doc 08 §6

- The working roles read tenant-wide. Before, design doc 08 §6 marked these cells "S" (scoped) and nothing was granted.
- A library that must stay private is closed on its Access screen.
- Library manager admin keys, report:view and audit:view cannot be granted on a library or folder.
