# Docs setup warnings: one-click link to add what is missing

Date: 23 Dec 2026. Thread "Add quick-fix links to Docs setup warnings". Requested by Tamer.

## Owner ask

On Docs Administration > Document types, with nothing set up yet, the page shows two warnings:
"Add at least one numbering rule before this." and "Add at least one confidentiality level before this."
Tamer wants a link beside each warning to add the missing item quickly.

## What was built (munaxa-docs#217)

- Every "Add at least one ... before this." warning now has an **Add <name>** button on its right
  (for example "Add numbering rule", "Add confidentiality level"). Arabic: "أضف <name>".
- The button opens the screen for the missing item **with its Add form already open**
  (link ends in `?add=1`). The list component opens the form once and removes `?add=1` from the
  address bar, so reload or Back does not open it again.
- Same shared warning is used on 5 screens, so all get the link:

| Screen | Warning | Button opens |
|---|---|---|
| Document types | numbering rule | Numbering, add form |
| Document types | confidentiality level | Confidentiality, add form |
| Templates | document type | Document types, add form |
| Templates | confidentiality level | Confidentiality, add form |
| Entities | company | Companies, add form |
| Branches, Departments | entity | Entities, add form |

- Templates used to show only the first missing item; it now shows one warning per missing item.

## Files

- `apps/web/src/features/admin-shared/screen.tsx` (warning gets `href` + button)
- `apps/web/src/features/admin-shared/resource-list.tsx` (`?add=1` opens the add form once)
- 5 screens pass the target page; `packages/i18n` en + ar text `admin.list.addPrerequisite`
- New test: Templates warnings link to `/admin/document-types?add=1` and `/admin/confidentiality?add=1`

## Security

UI only. No new API, permission or data. The target page still checks its own permission; an admin
without it sees the normal "not allowed" page. `?add=1` only opens a form the user could already open
with the Add button.

Merged: munaxa-docs#217 squash ba58e87 (all checks green).

## Follow-up owner asks, all in munaxa-docs#218 (MERGED, squash 9716dc3, all 24 checks green)

1. **(09:58) A different separator for each part of a numbering rule.** Every part after the first
   has a separator picker: "Same (-)" (the rule's, default), `-`, `/`, `.`, `_` or None, e.g.
   `QMS/QA-2026.0042`. Optional `separatorBefore` per segment (jsonb, no migration; old rules
   unchanged). Formatter and manual-number matching use it; a dropped optional part takes its
   separator with it; the optional-part safety check covers both sides. Issued numbers never change.
2. **(10:04) A document of a type with no approval got no number.** Numbers were only assigned at
   approval, which such a type never reaches. Now the number is drawn and assigned on upload, in the
   same transaction (reservation without a workflow instance, already allowed by the DB check).
   Documents uploaded before this stay unnumbered (no backfill).
3. **(10:05) The path at the top did not take you there.** "Documents" linked to a bare `/documents`,
   which follows the remembered last folder (the one you are in), so it did nothing. Now
   `/documents?start=1`. On the document page, library and folder are links and the document title is
   the last item. Path links underline on hover. Document-page visual baselines refreshed (taken from CI).
4. **(10:08) On/off switches not aligned with their text.** The switch sat on the label's text line.
   All `SwitchField`s (31) and the boolean Settings cards now use one centred row, hint below.
5. **(10:11-10:12) Right-click like Windows Explorer.** Folder rail: Open, New folder, Add document
   (uploads into that folder), Properties (name, description, location, subfolders), Permissions.
   Document list: Open, Properties (side panel), Permissions, Download. Items follow the reader's
   permissions (`folder:manage`, `document:create`, `document:permission:manage`); the API still
   checks every write.
6. **(10:17) How to fill Key and Code.** Every admin add form fills an empty Code from the name's
   initials (`Standard Operating Procedure` -> `SOP`) and an empty Key as `lower-case-words`, until
   the person types there; existing records untouched. Hints now explain each with an example (en + ar).

The owner's second screenshot ("Also link here", confidentiality level warning) is the same warning,
already covered by #217.

## Status

Integration fixtures (antivirus, idempotency) used a numbering rule with no segments, which the
product refuses; with item 2 every number was the same empty string, so they now use one counter.


Not deployed: everything reaches Testing at the next Docs update (no migration needed).

## Addendum: on Testing (23 Dec 2026, 11:31 UTC)

Owner asked at 11:16 UTC whether the fixes were on Testing; they were not (Docs ran 964e0b7). Owner chose
"Yes, update Docs now" on the card. After the Docs image publish for 9716dc3 passed (run 51316898633),
the Testing deploy workflow was dispatched by hand (run 51319439390): docs 964e0b7 -> 9716dc3, all other
apps unchanged, docs migrate exited 0 (no new migration), every Testing service stable at 11:31 UTC.
docs#217 and docs#218 are now live on Testing. Testing auto-stop unchanged (14:45 Amman).
