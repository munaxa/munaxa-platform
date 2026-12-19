# Docs walkthrough, addendum 02: the remaining open items fixed

19 Dec 2026. Owner's ask (15:28 UTC): "Fix", meaning the items that [01-fixes.md](01-fixes.md) left open.
Code: [munaxa-docs#209](https://github.com/munaxa/munaxa-docs/pull/209). Not deployed. No database migration.

## What was fixed

| Item | Before | Now |
|---|---|---|
| **M-6** status while a change is in progress | A published procedure being revised showed only "Draft" / "Checked out" / "In review". A reader could think it was no longer in force. | It shows **Published**, with "New version: Checked out" (or Draft, In review…) under it. This applies to the library list, Home, the library panel and the record page. ([record](screens/fix2-record-published-new-version.png), [library](screens/fix2-library-published-new-version.png)) |
| **M-7** file stored while the scanner was off | The upload looked fine ("Already stored"), and filing it then failed with "still being checked for malware", although nothing was checking it. | The upload dialog says the file "could not be checked for malware because the scanner was unavailable. Remove them and upload them again in a few minutes" ([screen](screens/fix2-upload-scanner-down.png)). Uploading the same file again once the scanner is back re-checks it. Tested: FAILED, then CLEAN. |
| **M-8** changing a role signed its holders out | "Your session has expired" for everyone who held the role. | Their old rights still stop at once. The browser quietly renews the session, and the person stays on the page they were opening. A session that has really ended (signed out, disabled, expired) is still cleared. |
| **L-6** mixed date formats | "12/19/2026" in some places, "Dec 19, 2026" in others, and "2026-12-19 – —" for effective dates. | One format everywhere ("Dec 19, 2026"; with the time where a time matters), in the person's language. "Effective from Dec 19, 2026" when there is no end date. |
| Closed library name in the rail | A library closed to a person still showed in their libraries list by name, and opened onto nothing. | The rail lists only libraries the person can open. Tested: with the Approver grant removed, Lina saw no library while Omar still saw it. The admin Libraries screen still lists every library. The empty text now says "There are no libraries you can open yet. An administrator sets them up and gives access." |

Also fixed while checking:

- A checked-out row's lock badge and **Check in** button pushed the title down to "W…". They now sit under the title.
- The library panel's recent activity showed codes (`DOCUMENT_VIEWED`). It now shows words ("Document viewed"), with the code on hover.

## Checks

- Unit tests: API 1,158 passed. Web (logic + accessibility) 552 passed. Lint clean on the changed files.
- Each item above was checked in a local run in the browser, as Omar (author), Lina (approver) and the admin.
- CI on munaxa-docs#209 must pass before merge (standing rule).

## Still open

- **Reopen** is open to any editor of the document, not only its original author. This is unchanged and was not on the fix list.
- **Deploy.** The next Docs update on Testing needs `docs-migrate` for the earlier migration `20261219100000_working_role_defaults` (from #208). Testing stays off until Tamer says start.
