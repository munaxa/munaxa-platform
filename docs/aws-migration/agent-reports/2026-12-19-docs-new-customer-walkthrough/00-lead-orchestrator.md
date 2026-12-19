# Docs walked through as a new customer, 19 Dec 2026

Owner ask (Tamer, 19 Dec 09:54 UTC): "Go through docs as a new customer [who] wants to set up the
application, and as a user who will add a document, getting approval then change it then another
approval or rejection. Try to test in depth."

## Verdict

**A new customer cannot finish this journey today without help from us.** Setting up the
organisation works, and the first approval works end to end (two stages, right people, number
`SOP-2026-0001`, history with comments, publish). But:

1. With the built-in roles, an Author and an Approver cannot use Docs at all. I had to change the
   roles by hand to go on.
2. After an approver asks for changes, or rejects with "Return to the author", the document is stuck
   for ever: there is no way to reopen it, fix it and send it again. The author is not even told.

Count: **3 Critical, 5 High, 9 Medium, 7 Low.** No code was changed and nothing was deployed.

## How it was run [V]

- Testing on AWS is off (owner rule: it stays off until Tamer says start), so Docs ran **locally**
  from `munaxa-docs` main `3fa4b54` (18 Dec), with PostgreSQL 16 and Redis in the container, shared
  UI packages from `munaxa-platform` built locally at the version the lockfile names (1.7.0).
- New customer: **Nour Engineering** (`nour`), made with the real provisioning command
  (`node dist/provision.js`), which creates the company and its first administrator, Rania.
- Everything after that was done **in the browser** (Chromium, 1440x900), as the people would:
  - Rania (Tenant administrator) set up the organisation.
  - Omar (Author, Engineering) added documents.
  - Lina (Approver, Quality) and Sami (Approver, Quality) decided.
- Local differences from the real service, none of which changes a finding:
  - Password sign-in instead of Munaxa sign-in (Identity is not run locally).
  - No email (in-app notifications only).
  - File storage on disk.
  - The malware scanner is a tiny local stand-in that answers "clean" (the real one is c-icap and
    ClamAV). Without a scanner, Docs refuses to file anything, which is correct.

## What a new customer did, step by step

| Step | Result |
| --- | --- |
| Sign in as the first administrator | Works. Home has no "getting started" help (M-9). |
| Add departments Engineering and Quality | Works. |
| Add users Omar, Lina, Sami with role and department | Works. No password field, so I used "Set password" from the row menu. The Users table is unreadable (M-5). |
| Add confidentiality levels Internal and Confidential | Works. |
| Add numbering rule `TYPE-YEAR-COUNTER`, restarting each year | Works, with a live example. |
| Add approval groups "QA reviewers" (Lina) and "Quality managers" (Sami) | Works. |
| Add library "Quality management" with top folder "Procedures" | Works. |
| Add a two-stage approval workflow, each stage "Return to the author" if rejected | **The approvers have to be typed as codes** (H-1). A typo is saved and published (H-1). |
| Add document type "Standard operating procedure" | Works, with pickers. |
| Omar opens Documents | **Blocked.** No Documents menu, then an error page (C-1, C-2). Fixed by hand by editing the Author role. |
| Omar uploads "Welding procedure.pdf" | Works after the role edit: malware check Clean, preview shows the PDF. No title field: the file name is the title. |
| Omar submits for approval | Works, but the button is only on the Approvals tab (L-3). Number `SOP-2026-0001` shown as Pending. |
| Lina sees and decides | **Blocked.** Her Approvals page says "You do not have permission" and her Home crashes (C-1). Fixed by hand by editing the Approver role. Then she gets the notification and the task. She cannot approve from the document page (H-4). |
| Lina approves, Sami approves | Works. Status **Approved**, not Published, although the workflow said "Publish immediately" (H-2). |
| Rania publishes (Revisions tab) | Works: Published, effective today. |
| Omar changes it: Check out | Works, but **the document page then shows no Check in button** for him (H-4). Check in from the library row works: revision R1 in draft. |
| Omar submits R1, Lina **Requests changes** | The document becomes "Changes requested" and is **stuck**: no check-out, no resubmit, no reopen (C-3). Omar gets **no notification** (C-3). |
| Second document: Lina approves, Sami **Rejects** (return to author) | Same dead end: "Changes requested", no way forward, no notification to Omar (C-3). Home "Rejected" stays 0 (M-4). |
| Third document on the mistyped workflow | Submit refused with only "Some of the details are not valid." (M-1). The server knows the reason: "These resolved to nobody: GROUP:qa-reviewerz". |

## Findings

### Critical (the journey cannot be completed)

**C-1. The built-in Author, Approver and Reader roles cannot use Docs.**
- What happens: Omar (Author) has no Documents menu, and `/documents` says "You do not have
  permission". Lina (Approver) cannot open her own Approvals page, and her Home page crashes with
  "Something went wrong".
- Why:
  - As shipped, Author holds only `delegation:manage` and `notification:manage`. Approver holds only
    `document:approve` and `document:reject`.
  - The design (`08-permission-model.md` §6) says these roles get document access "where explicitly
    granted on a library or folder". But the server's permission check (`RbacGuard`) only looks at
    the role's own permissions, so a library grant never gets anyone past it. I tested this: a
    library grant made through the API changed nothing.
  - There is also **no screen** to grant access on a library or folder. The only access screen is
    per document.
- Why Testing did not show it: everyone used admin.tamer, who is a Tenant administrator.
- Workaround a customer would not find: Administration > Roles > Author/Approver > tick the document
  permissions.
- Screens: [author-error-page](screens/author-error-page.png),
  [role edit](screens/admin-role-author-ticked.png).

**C-2. The Documents page crashes for anyone who may add documents but is not an administrator.**
- `documents/page.tsx` loads the document types, categories and levels from `/configuration/*`
  whenever the person may create a document. Those routes need `configuration:view`, which only the
  Tenant administrator and the Document controller hold, by design.
- So an Author gets the error page even after C-1 is worked around. I also had to tick
  "configuration: view" on the Author role.

**C-3. "Request changes", and "Reject" with "Return to the author", are a dead end.**
- The document goes to `CHANGES_REQUESTED`. From there the code allows only "back to Draft" or
  "Delete", and **no action does "back to Draft"**:
  - The lifecycle comment says the author "reopens" it, but no reopen route or button exists.
  - Check-out is refused (`INVALID_TRANSITION`).
  - Submit is refused (`VALIDATION_FAILED status CHANGES_REQUESTED`).
- The author is never told:
  - "Request changes" raises only `workflow.cancelled`, which the notification service ignores.
  - Only `document.rejected` makes a notification.
- For a revised document, the library then shows the whole document as "Changes requested", while
  the published revision is still the one in force.
- Screens: [omar-changes-requested](screens/omar-changes-requested.png),
  [omar-rejected-approvals](screens/omar-rejected-approvals.png).

### High

**H-1. Workflow approvers are typed as codes, and a wrong code is accepted.**
- "A named person" wants a user ID, "A department" a department ID, "An approval group" a group key,
  and "Everyone with a role" a role key. None of them has a picker or a list.
- I typed `qa-reviewerz`. It was saved, and the version was **published** without a warning.
- The mistake shows only when an author submits a document.
- Screen: [wf-group](screens/wf-group.png).

**H-2. "Publish: Immediately / On the effective date" does nothing.**
- The setting is stored (`onComplete.publish`), but the workflow engine never reads it. It only
  assigns the number and sets `APPROVED`.
- Every approved document waits for someone with `document:publish` (administrator or document
  controller) to find **Publish** on the Revisions tab.
- Until then, the revision still says "In approval".
- Screen: [sami-after-approve](screens/sami-after-approve.png).

**H-3. Everyone is signed out every 15 minutes, even while working.**
- The web app saves the refresh token but never uses it. It is read only at sign-out.
- So the session ends when the 15-minute access token ends, and the person sees "Your session has
  expired".
- The design (`17-security-architecture.md`) says sessions use a rotating refresh token.

**H-4. On the document page, the web app does not know who is signed in.**
- `app/layout.tsx` gives the session `userId: null`, and nothing fills it in.
- So these do not appear on the document page:
  - The lock holder's **Check in** and **Cancel check-out** ([screen](screens/omar-checked-out-reload.png)).
  - The approver's **Approve / Reject** (the approvals panel compares the tasks with the user id).
  - Signing.
- Workarounds: check in from the library row, approve from the Approvals page.

**H-5. Nothing tells a new customer the order of set-up.**
- There are 22 administration pages.
- Some needs only show up when you try. For example, document types need a numbering rule and a
  confidentiality level first.
- And, after C-1, the roles still need hand changes before anyone but the administrator can work.

### Medium

- **M-1.** The submit error for a broken workflow shows only "Some of the details are not valid.".
  The server's exact reason ("These resolved to nobody: GROUP:qa-reviewerz") is not shown.
- **M-2.** A new stage's default approver is "the author's manager", but a user has no manager
  field. A stage left at the default can never be done.
- **M-3.** The approval notification reads "You have an approval to decide at "QA review" on —, due
  —" (number and date missing). The Approvals card shows a code: "Asked because:
  GROUP:qa-reviewers" ([screen](screens/lina-approvals.png)).
- **M-4.** Home "Rejected" stays 0 after a rejection. "My recent activity" shows raw codes
  (`LOGIN_SUCCEEDED`) ([screen](screens/admin-after-login.png)).
- **M-5.** The Users table is unreadable, even at 1920 px wide:
  - Name, Email, Roles and Departments are squeezed to about 60 px ("Sa…", "sam…").
  - The headers overlap.
  - There is a second, empty Status column.
  - [Screen](screens/admin-users-1920.png).
- **M-6.** After check-in, the whole document is shown as Draft. After a return, it is shown as
  Changes requested. Meanwhile the published revision is still in force, and readers see the wrong
  state in the list.
- **M-7.** A file stored while the scanner was off or failing can never be filed again. The same
  bytes are recognised ("Already stored") and the old unscanned copy is reused. The message says
  "still being checked for malware", which is not true for a skipped scan
  ([screen](screens/omar-after-file.png)).
- **M-8.** Changing a role signs out everyone who holds it, with "Your session has expired". The
  role editor says they are only "re-evaluated on their next request".
- **M-9.** For a new customer, the empty Home and the empty folder do not help. The folder says
  "Nothing configured yet. Add the first one to get started." with no link.

### Low

- **L-1.** Library, confidentiality and retention "Code" fields say "It appears in document
  numbers". These codes are not number parts.
- **L-2.** The "Set password" dialog does not name the person.
- **L-3.** On a draft, "Submit for approval" is only on the Approvals tab. Overview has no next step.
- **L-4.** The Reject dialog asks "Say what needs to change", the same words as Request changes.
- **L-5.** The "no permission" page shows the Administration subtitle "How this organisation is
  configured.".
- **L-6.** Dates are mixed: "12/19/2026" in some places and "Dec 19, 2026" in others.
- **L-7.** Publishing a workflow version, which can never be edited afterwards, has no confirmation.

## What worked well [V]

- Provisioning a customer and its first administrator.
- Departments, users with role and department, levels, numbering with a live example, approval
  groups, library with a top folder, and document types with pickers.
- Upload with malware check, and the in-browser PDF preview.
- Number reserved at submit and shown as Pending, then confirmed at approval: `SOP-2026-0001`,
  restarting each year.
- Two-stage routing to the right group members. Each stage waits for the one before.
- Assignment notifications with a count on the bell and on Approvals.
- Full approval history with every comment, including "Earlier attempts".
- Publish with an effective date. Check-out lock with expiry. Check-in from the library with "What
  changed". Revision R1 kept beside the published Original. Compare revisions.
- A broken workflow is caught at submit, before anything is routed to nobody.

## Not tested

- Munaxa sign-in through Identity, and cloud set-up from Control. Those need Testing.
- Email.
- Arabic screens.
- Phones.
- Signatures, templates, bulk actions, retention and search in depth.

## Proposed next step [R]

Fixing the bugs (C-2, H-2, H-3, H-4, M-1, M-3 to M-8, Lows) is repair work. Three items need new
screens or rules, so they need Tamer's yes first (owner rule 2 Dec):

1. A **library and folder access** screen, plus a decision on what the built-in roles get by
   default (C-1).
2. A **Reopen** action after Request changes or Reject, and the author's notification (C-3).
3. **Pickers** instead of typed codes in the workflow editor, with a check at publish (H-1).

A short **set-up checklist** on the administrator's Home (H-5, M-9) would be a fourth, optional
item.
