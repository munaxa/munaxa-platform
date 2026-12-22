# Docs: one way to give access, plain permission names, readable notification dates

22 Dec 2026. Thread "Redesign the Docs app" (follow-up). Owner asked "Suggest fix for the 2" (16:49 UTC), then "Ok go" (16:58 UTC).

## Problems Tamer saw

1. The permission picker showed technical names such as `document:view` (41 of them, with Allow/Deny) on a single document's Permissions page, while folders already used three plain levels.
2. Notification texts showed dates as ISO strings, e.g. `Deadline: 2026-12-29T09:07:57.935Z`.

## What was built (munaxa-docs#215)

| Change | Where |
|---|---|
| A document's Permissions page gives access like a folder: Read / Add and edit / No access per person, role or department. One shared component for both pages. Older entries that are not one of the three levels show as "Custom" and can be removed or replaced. | `apps/web/src/features/access/access-list.tsx`, `access-screen.tsx`, `permissions/permissions-screen.tsx` |
| Every permission has a plain English and Arabic name with the technical key in small text underneath: inside a role (Administration), in the permission list and in "What one person actually holds". Areas get plain names. The organisation-wide decision reads "The whole organisation". | `permissions/permission-label.tsx`, `permission-names.ts`, `admin-identity/permission-matrix.tsx`, `admin-identity/permissions-screen.tsx`, i18n `permissions.names.*`, `permissions.areas.*` |
| Notification dates (`dueAt`, `startsAt`, `endsAt`, `expiresAt`, `occurredAt`) are written in the message language and the organisation time zone (`locale.timezone`), e.g. "29 Dec 2026, 15:00"; date-only values read "1 Sep 2026". Notifications sent earlier with ISO dates are rewritten the same way when the inbox shows them, in the language of the message. | API `notification/domain/date-values.ts`, `notification.service.ts`; web `notifications/readable-body.ts` |

No schema change, no API change, no new permission. The access levels write the same explicit Allow/Deny entries as before, so enforcement is unchanged.

Not built (offered, not confirmed): a Work-style list of role switches.

## Checks

- Web: tsc, eslint, logic + a11y tests 553 pass; i18n tests pass; API tsc + notification tests (new `date-values.spec.ts`).
- Real local stack (Postgres, Redis, API, web) screenshots in English, Arabic and dark mode; copies in the project files folder `designs/2026-12-22-docs-reading-desk/built/permissions-dates/`.
- CI on munaxa-docs#215.

Not deployed.
