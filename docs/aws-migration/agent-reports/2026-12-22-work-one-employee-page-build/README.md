# Work: one employee page (build)

Date: 22 Dec 2026. Asked by Tamer. Code: [munaxa-work#194](https://github.com/munaxa/munaxa-work/pull/194), squash-merged as `54ac3e3`. Not deployed.

## What the owner asked

- Put each employee on one page instead of a Profile page and a separate Job page. No "Open job" button and no "Another job" button, because nobody holds two jobs and the API already refuses a second running job.
- Show the job as position and department, never as a number like AMCO101.
- Remove the person number from the pages and from the Add person form. Work still makes the number itself.
- Make every field changeable on that page: a Change button opens a side panel with Save and Cancel.
- Add all the hiring information a company in Jordan needs to the Personal tab (marital status, spouse, children and so on). Family members with a disability are left out, as the owner asked.
- Type the job description once on the position (Settings › Company structure › Positions, English and Arabic). Each holder's Job tab shows it read only.
- Change made after the screenshots: the job description sits under Contracts as an "Open job description" button, which opens the text read only in a panel.

## What was built

- **One page** `/people/<id>`: the side card and folder tabs Personal, Job, Attendance, Leave, Pay, Documents and More. Old `/employment/<id>` links now redirect to the right tab of the person page.
- **Personal tab**: identity (mother's name, birth date and place, gender, nationality, national number), family (marital status, spouse, children with name and birth date, tax flags), Social Security number and foreign documents, background (education and work history, languages, military service). Each box has a Change panel.
- **Server**: new family fields on the person (migration `20261222140000_person_family`), sensitive-read only and left out of the employee's own profile and of exports. The position description is limited to 8,000 characters.
- **Positions**: the add and change forms have English and Arabic description boxes.
- Removed: the person number field, "Open job", "Another job", and the old job record tabs file.

## Checks

- Admin: 146 test files, 1,266 tests passed. tsc and eslint clean.
- API: 1,536 tests. People: 201 tests, plus the repository integration test for the family fields. Organization: 166 tests.
- check-standards, localization, dependencies, architecture, migration safety and drift, OpenAPI: all passed. CI was green on `72ed4b7` before the merge.

## Security review

An independent review ([report](../2026-12-22-work-one-employee-page-security-review/)) found 0 Critical, 0 High, 0 Medium and 2 Low. Both Lows were fixed in `fe11e36`:
- L-1: the Identity panel shows nationality and national number only to readers who hold the rights that save them, so Save can't half-succeed.
- L-2: a new document number is recorded first. The old one is withdrawn only after that, at its current version.

The re-check found 0 open findings.

## Screenshots

Taken from the real admin site, served by a local fake API with test data only.

| | |
|---|---|
| ![Personal](screenshots/01-personal-en.png) | ![Job](screenshots/02-job-en.png) |
| ![Change identity](screenshots/03-change-identity-en.png) | ![Personal Arabic](screenshots/04-personal-ar.png) |
| ![Job Arabic dark](screenshots/05-job-ar-dark.png) | ![Positions change](screenshots/06-positions-change-en.png) |
| ![Job description button](screenshots/08-job-description-button-en.png) | ![Job description open](screenshots/09-job-description-open-en.png) |

`02-job-en.png` shows the description before it moved under Contracts. `08` and `09` show the final layout.

## Next Testing start

- Run migration `20261222140000_person_family`.
- Deploy the new Work API and admin images.
