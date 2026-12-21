# School admin: student profile, form pages and settings pages in the owner's look (21 Dec 2026)

Thread: "Redesign School cards like Work". Code: [munaxa-school#72](https://github.com/munaxa/munaxa-school/pull/72). No server change. Not deployed.

## What the owner asked

- "Propose a redesign, make the cards as work's cards, and redesign the upper menu in student profile also." Mockups were shown, and the owner picked **Tabs on top + More**.
- "Now you know my type in redesign, can you redesign the rest as i would?" The answer was yes, without mockups, with real screenshots before merge.

## What changed [V]

- **Student profile:** a header panel with initials, the name in English and Arabic, the status in words, and chips for the numbers and the admission date. Edit, Print card and App access are buttons; Open in Finance and Delete (only when the record can be deleted) sit under •••. There are six folder tabs (Overview, Parents, Academics, Attendance, Finance, Medical) and the rest sit under More. The Overview shows one big dark teal **Outstanding** card with "Open in Finance", plus light teal cards for Total fees, Paid and Credit. Details have no CAPS labels, and the enrolment history is a table. The QR field was removed from the details.
- **Clinic, Presence, Communication:** the table on the left, the form in a side panel (like Homework).
- **Library (Catalogue / Loans), Inventory (Items / Recent movements):** folder tabs, each with a table and a side form.
- **Admission:** numbered step pills (the current step is dark teal, done steps show a check).
- **Settings > Organization:** folder tabs, five plus More.
- **Reports, Timetable:** the filter card became one filter bar.
- **Everywhere:** small CAPS mono labels became calm sentence-case labels (CSS rule in globals.css).
- New locale keys in English and Arabic (page hints, "More", "Of {total} JOD fees", "Since", "Sent announcements"). "Munaxa" is untranslated.

## Checks [V]

- Typecheck and lint on the changed folders are clean, and Prettier was run. CI is on the PR.
- The screenshots were taken on a local preview with a mock API (real app code; mock data only for the preview).

## Not changed

- Profile tabs that were placeholders stay placeholders. No figures or features were added.
- Users, Roles, Fee items and Attendance settings only got the calm labels.

## Screenshots

01-04 student profile (More menu, Arabic, dark); 05 clinic; 06 library; 07 communication; 08 presence; 09 inventory; 10 admission; 11 organization; 12 reports; 13 timetable; 14 clinic Arabic; 15 library Arabic dark.

## Follow-up: picked tab in teal (owner, 21 Dec 22:02 UTC)

Owner: "The selected tab color should be in school color and the tab it self connect with the page." Two real-screenshot looks shown; owner picked **Teal tab + teal top edge**. The picked folder tab is now dark teal (primary-800, white text; primary-600 in dark mode) and sits on a 4px teal top edge of its page, with no gap, on every page with folder tabs (student profile, Academics, Library, Inventory, Organization). CSS only (globals.css). Screenshots in `selected-tab/`.

Owner then said "Do that for all tabs in school". The remaining tab bars now use the same teal folder tabs: Fees setup, the class page, Fleet & transport, and the employee profile. The employee profile also shows six tabs with the rest under More (it had up to 16), is as wide as the student profile, and its detail labels are no longer CAPS. Screenshots 09-14 are in `selected-tab/`.
