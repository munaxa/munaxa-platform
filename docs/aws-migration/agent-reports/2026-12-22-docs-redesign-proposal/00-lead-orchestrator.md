# Docs redesign proposal: three "out of the box" directions (22 Dec 2026)

**Owner ask (Tamer, 22 Dec 2026):** "Now check docs application for redesign, propose something out of the box."
**What this is:** a proposal with mockups only. No code changed, nothing deployed. The owner picks a direction (or parts of several), then it is built.

## How Docs looks today [V]

Taken from the real app's CI screenshot baselines in `munaxa-docs/apps/web/src/test/__screenshots__/` (main `1f44be8`): see `today/`.

- Home is a grid of white boxes of equal weight: 3 big + 4 small "My work" boxes, then Recently opened, Favourites, Recent activity, Delegation, then 9 "Organisation" boxes. Nothing says what to do first.
- The menu is a plain light list of 10 items on the page background.
- Statuses and figures still show CAPS words in places ("DRAFT", "PUBLISHED" under Users and Workflow).
- The document page is a title, a thin underline tab bar and two white boxes; the document itself (the file) is not on the page until you open Preview.
- Approvals is a plain card list; Search is a filter column plus white cards.
- It does not yet follow the look the owner picked for Work and School (one big dark card, light tinted cards, folder tabs, one table look).

## Three directions [R]

All three use the Docs colours from munaxa-platform (`themes/docs/palette.json`, brand #6B8E62, big card 800 #334B2C, menu 900 #24361F), the Docs logo from `assets/docs/logos/`, IBM Plex Sans/Arabic, and the owner's rules: one big dark card for what needs doing with a white button, very light green shadowed cards, statuses as words, dates like "18 Dec 2026", folder tabs with a solid picked tab. Sample person: Sally. Library and type names are the Docs demo starter's.

### A. Reading desk: the document is the hero
- `mockups/A1-reading-desk-home.png`: "Good morning, Sally"; big card "3 documents wait for your decision" + Start reviewing; four light cards (sent back, drafts, checked out, overdue); "On your desk" shows the documents you work on as sheets of paper (number, revision, status, format) instead of rows.
- `mockups/A2-reading-desk-review.png`: reviewing opens the document full size in the middle (Preview already exists), with a slim side panel: where it is in its approval steps (done, you, next), key facts, and "Your decision" (Approve / Send back / Reject) at the bottom.
- Best for: approvers and readers. Most different from Work and School.

### B. Lifecycle line: every document is a journey
- `mockups/B1-lifecycle-line-home.png`: top menu bar instead of a side menu. One line of stops across the page (Draft 12, In review 4, Sent back 1, Approved 2, Published 38, Expired 1, Archived 9); pick a stop and the table below shows those documents (in the owner's table look: dark green header, Arabic title under the English, Open + •••).
- `mockups/B2-lifecycle-line-document.png`: the document page opens with "Life of this document": its revisions as stations on a line (Rev 0 superseded, Rev 1 published, Rev 2 in review now, next: Published), then folder tabs Overview / Approvals / Revisions / Signatures / History / Access.
- Best for: document controllers and managers who track where things are. Closest to the existing data.

### C. Explorer: Docs feels like a desktop file browser
- `mockups/C1-explorer-documents.png`: slim icon menu; Library, Folder, Documents and a preview side by side in columns (like Finder's column view), so the whole path stays in view; the preview pane shows the first page, status, Open / Review now, key facts and the latest steps.
- `mockups/C2-explorer-command-bar.png`: one "Find or do anything" bar (Ctrl K) that finds documents and also offers actions on them (Approve, Check out) and pages to go to.
- Best for: people who file and find many documents every day.

## What each one needs beyond a new look [V]/[O]

| Piece | Exists today? | Needs owner yes |
| --- | --- | --- |
| Big card + light cards, word statuses, folder tabs, owner's table look | Data exists (dashboard figures, statuses) | No, look only |
| A1 paper sheets on Home | Yes, from documents you work on (recent, drafts, checked out) | No |
| A2 full-size document beside the decision | Preview and approve/send back/reject exist | No |
| B1 count per status for all libraries | Yes (Home "Documents by lifecycle status") | No |
| B2 revisions as a line | Revisions and approvals exist | No |
| C1 column browser | Libraries, folders, documents exist; layout is new | No |
| C1 picture of the first page in the list | No page pictures are made today (the mockup draws a sheet) | **Yes, new server work** if real page pictures are wanted |
| C2 actions inside Ctrl K | Search exists; actions from the bar are new | **Yes, new feature** |

Arabic (right to left) and dark mode follow whichever direction is picked; mockups are English light only for now.

## Recommendation [R]

**A (Reading desk)** for Home and the document page, because Docs is the one app where people mostly read and decide, and today the document itself is hidden. B's "Life of this document" line fits well inside A's document page if the owner wants both. C's column browser could replace the Documents page later.

## Files

- Mockups (HTML made for this proposal, not the real app): `mockups/`; source in project files `designs/2026-12-22-docs-redesign-proposal/source/`.
- Today's real screens: `today/`.
