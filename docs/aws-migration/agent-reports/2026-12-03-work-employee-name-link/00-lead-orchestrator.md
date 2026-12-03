# Work Employees list: the name opens the profile (3 Dec 2026)

**Owner ask (Tamer, 3 Dec 2026, 21:13 Amman):** "When click on employee name will open his profile, no need for separate open profile".

## Result

- **[V]** munaxa-work#111 MERGED as `5776467` (squash) on the owner's decision card (18:37 UTC). All CI checks green (Lint · Typecheck · Test · Build, Standards · Architecture · Localization, Product isolation, Mobile, Images).
- **[V]** Employees list (`apps/admin/src/people/employee-table.tsx`): the employee's name ("Name, employee number") always opens the person profile `/people/{id}`. The profile links on to the job.
- **[V]** The per-row "Open profile" link is removed (`apps/admin/src/app/people/page.tsx`), along with its unused text `admin.people.openProfile` in English and Arabic. "Activate" (Draft people) and "Give a job" (people without a job) stay.
- **[V]** Unit test updated: the name links to the profile.
- Presentation only. No API, permission, data or migration change, so no security review was requested.

## Evidence

- Screenshots, English and Arabic, rendered from Work main plus this change on a local copy with sample data (Testing is off): `/mnt/project-files/screenshots/2026-12-03-employees-list/employees-{en,ar}-name-link.png`.

## Open

- **[R]** On the Arabic screen, the name and number are separated by the Latin comma "," rather than the Arabic "،", and the breadcrumb shows "الموظفون" twice (People group and Employees page share the same word, which also triggers a duplicate React key warning in development). The owner was told about both. They are not fixed yet.
- **[O]** Not deployed. It arrives with the next Testing update.
