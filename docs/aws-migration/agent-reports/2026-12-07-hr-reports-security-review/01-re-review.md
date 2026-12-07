# Re-review of fixes: munaxa-work#127 at `c77415e`

- **Date:** 7 Dec 2026, ~20:50 UTC
- **Commits checked:** `743b351` (report builders split under the 400-line file budget; Standards check fix) and `c77415e` (fixes).

| Item | Status | What was checked [V] |
| --- | --- | --- |
| L-1 cross-site downloads | **Fixed** | `app/reports/[report]/route.ts` returns 404 when `Sec-Fetch-Site` is `cross-site` or `same-site`, before any session or API read. Downloads from the Reports page itself (`same-origin`) work. Old browsers without the header are let through (accepted). |
| L-2 leave/claims second check | **Documented** | Comment in `leave-reports.ts`: Leave has no bulk export endpoint, so `leave.export` is checked by the route from the server-side session; every list read is still checked by the API. The gate holds; accepted. |
| I-4 salary change amounts | **Fixed** | Before, after and difference now use the money format with three decimals. |
| Refactor `743b351` | **No change in behaviour** | Employee list and salary changes moved to their own files; `build.ts` maps the same 14 ids; the same reads (`/compensation/adjustments`, `/compensation/components`) and gates apply. |
| I-1, I-2, I-3 | Left as is | Information only. |

**Result after fixes: 0 Critical, 0 High, 0 Medium, 0 open Low.** Clear to merge once CI is green. The build thread merges; the reviewer did not merge munaxa-work#127.
