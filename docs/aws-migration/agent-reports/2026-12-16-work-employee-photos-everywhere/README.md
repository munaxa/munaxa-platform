# Work admin: employee photo on every screen, and the new employee profile page (16 Dec 2026)

Owner test on Testing, 16 Dec 2026 (Tamer): "In website under people/all employee i can see the employee image, but it not reflect to all website employee." Then: "Also redesign employee profile page and the above menu, show me".

## 1. Employee photo everywhere (built)

PR: munaxa-work#176, MERGED `0243f3f`.

Before: the photo showed on People > All employees, the person page and the job page. Every other place showed initials, because those screens read jobs (`/employments`), which carry no picture.

Now one avatar component (`apps/admin/src/shell/person-avatar.tsx`) draws the picture, or initials when there is none, in:

- every table row drawn with `JobName` / `PersonName`: attendance views and punches, leave register, requests, balances and stand-ins, loans, onboarding, letters issued, pay changes (salaries, one-time, adjustments)
- the attendance Overview "people behind a tile" list
- People > Employment directory, person page, job page
- organisation chart unit heads
- the top bar people search

How the photo is found: `apps/admin/src/shell/person-photos.ts` reads the People register (`/people?page=N&size=100`, at most 10 pages) once per request (React `cache`) and maps person to photo reference. Jobs (`jobPeople`, `completeJobs`) carry `personId` and the photo reference, the photo only when the reader may read the person (the job has a name). Screens that only print names as text skip the read. Pictures are `<img loading="lazy">` to the existing `/people/{id}/photo` route, and only for people who have one.

Not changed: Approvals and Home rows keep their request-type icons (they had no person circle).

Access: no new endpoint or permission. The register read and the photo route both need `people.person.read`, as on All employees. Readers without it (manager, company doctor, salary viewer, employee) get no photos and keep initials.

## 2. Security review

Reviewer thread "Review employee photos security", head ecbbb78: **0 Critical, 0 High, 0 Medium, 2 Low, 5 Info. Nothing blocks merge.**

- L-1: up to 10 register reads per page render (latency; also pulls sensitive fields into server memory for readers holding read-sensitive, never rendered; photos stop after 1,000 people). Accepted for now; a narrow People "photo references" read is the follow-up if large companies need it.
- L-2: each face is its own no-store request against the reader's API budget. Accepted: keeps the 3 Dec no-store decision for photos.

## 3. Employee profile page redesign (built, owner pick B)

Mockups (same information as today, nothing new):

- A, Banner with tabs: [EN](mockups/A-banner-tabs-en.png), [AR](mockups/A-banner-tabs-ar.png)
- B, Side profile card: [EN](mockups/B-side-card-en.png), [AR](mockups/B-side-card-ar.png)

Owner, 16 Dec 07:37 UTC: "B design is good but no need for the upper menu bar".

Built in munaxa-work#178:

- Profile card on the side (sticky on wide screens): photo with a camera button that opens the photo form in place, name in both languages, employee number, job, department, start date, main phone and email, and links to Activate / Open their job / Roles and access when the reader may use them.
- The "On this page" bar is gone on the person page (`shell/on-this-page.tsx` skips `/people/<id>`).
- Jobs and sign-in, Contacts, Address, Emergency contact and Legal name are boxes with an icon. Each "Add ..." link is now a "+ Add" / "Change" button in its own box; the form opens inside that box (`?add=`), with Save and Cancel. Buttons and forms show only to readers People would accept the change from, as before.
- Arabic: the page mirrors; dates and numbers stay in their own direction.
- No new endpoint, permission or data. Screens: [EN](built/profile-en.png), [EN with a form open](built/profile-en-add.png), [AR](built/profile-ar.png), [AR photo form](built/profile-ar-photo.png) (local preview with sample data).

## 4. Status

- work#176 MERGED `0243f3f` (16 Dec 08:16 UTC).
- work#178 MERGED `4bfada0` (16 Dec 08:34 UTC).
- Testing continuous deployment (every 15 minutes) moves the Work admin image pin to the newest main, so the running Testing picks up each merge about 15-30 minutes after it lands. Testing stops at 14:40 Amman.
