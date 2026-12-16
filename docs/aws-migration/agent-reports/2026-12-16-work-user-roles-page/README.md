# Work admin: a person's roles page redesigned (16 Dec 2026)

Owner (Tamer), 16 Dec 2026 09:28 UTC, while testing on Testing: "Redesign users manage role, show me first", with a photo of the page at Settings > Users and roles > a person. It showed a long stack of roles, each with a paragraph of description cut off on the right and a big "Give role" button.

## What was shown first

Two mockups, English and Arabic, in the admin look (dark maroon menu, white panels) with the side person card of the new employee profile page (work#178):

- **A, switch list** (recommended): roles grouped by area, one line each, "More" for the full text, an on/off switch, the roles held now named at the top. Turning a role off opens a confirmation pop-up.
- **B, Has now + table**: the roles held now as cards with Take away, then one table to give the rest.

Owner picked **A** on the decision card at 09:32 UTC.

Mockups: `1-mockup-A-switch-list-en.jpg`, `2-mockup-A-switch-list-ar.jpg`, `3-mockup-B-has-now-table-en.jpg`.

## What was built: munaxa-work#179 (MERGED `e6f466c`)

Page `/access/<membershipId>` (apps/admin):

- **Side column**: person card (initials circle, name, sign-in address or employee number, membership status, job title, joined date), then the existing Sign-in and Job sections in one panel. These sections are unchanged.
- **Munaxa Work roles** box: "Has N of M", the roles held now as chips, then the roles grouped as Company, People and HR, Pay, Everyday work. Each row has an icon, a short name, a "Two-step" tag where the role needs two-step verification, "Since <date>" when held, one line of what it does, **More** (the full description, plus the two-step note), and a switch.
- **Extra permissions beside their roles** box: the four `work-extra-` roles, same rows.
- **Switch off -> on** gives the role at once (same `giveRole` server action, `PUT /identity/members/{id}/work-roles/{key}`).
- **Switch on -> off** opens a pop-up: "Take away "<role>" from <name>?" with Cancel and Take away (owner rule 14 Dec 2026: every remove asks first). Only the pop-up's Take away sends `takeRole` (`DELETE`).
- **Arabic**: role names and one-liners are now in Arabic (before, Identity's English names showed on the Arabic page), and the full description has an Arabic version. "Munaxa" stays in Latin letters.
- A role Identity adds later that Work's list does not know still shows, under "Other roles", with Identity's own name and the first sentence of its description.

Screens from the built page (dev server with a mock API): `4-built-roles-en.jpg`, `5-built-roles-ar.jpg`, `6-built-more-en.jpg`, `7-built-take-away-popup-en.jpg`.

## Rules kept (no behaviour change)

- Each role is still given or taken away on its own form, so Identity judges each change by itself: no giving a role to yourself, separation of duties, the last administrator, a recent two-step sign-in for privileged roles, and who may give which role.
- Two-step roles (Identity `requiresMfa`): organisation administrator, HR administrator, HR officer, payroll administrator, payroll approver, salary viewer, company doctor. Extras have no two-step requirement (owner decision 13 Dec 2026).
- No new endpoint, permission, migration or role. This is layout and text only.

## Checks

- Locally: admin typecheck, lint, all vitest tests (1232, plus 1 new test for the grouping, switches and Arabic names), and the localization, dependency, architecture and standards gates pass.
- CI on munaxa-work#179: all 5 checks green (Lint · Typecheck · Test · Build, Images, Mobile, Standards, Product isolation); squash-merged as `e6f466c`.

## Files

- `apps/admin/src/access/role-catalogue.ts` (new): areas, icons, and short names, lines and full text from the locale files, falling back to Identity's text.
- `apps/admin/src/access/role-switch.tsx` (new, client): the switch and its pop-up.
- `apps/admin/src/access/member-card.tsx` (new): side person card.
- `apps/admin/src/access/sections.tsx`: role rows and boxes.
- `apps/admin/src/app/access/[membershipId]/page.tsx`: two-column layout.
- `apps/admin/src/shell/confirm-delete.tsx`: `DialogForm` exported, so the pop-up looks the same as every Delete pop-up.
- `apps/admin/locales/en.json`, `ar.json`: `admin.roles.catalogue`, `admin.roles.area` and the pop-up texts.

## Deploy

Admin image only. It reaches Testing through continuous deployment after the merge. There is no migration, no roles reseed and no Identity restart.
