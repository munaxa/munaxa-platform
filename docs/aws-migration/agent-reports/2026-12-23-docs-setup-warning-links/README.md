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

## Status

See the PR for check results and merge. Not deployed: reaches Testing at the next Docs update
(no migration needed).
