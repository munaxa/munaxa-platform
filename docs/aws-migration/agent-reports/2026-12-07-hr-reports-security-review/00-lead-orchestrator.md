# Security review: Work HR reports as Excel (munaxa-work#127)

- **Date:** 7 Dec 2026, 20:15-20:45 UTC
- **Reviewed:** [munaxa-work#127](https://github.com/munaxa/munaxa-work/pull/127) at `9ae3b77`, branch `claude/project-thread-ib25d7` (Work admin Reports page, 14 Excel downloads). 25 files, +4,798 lines, admin portal only; no API, database or Identity change.
- **Reviewer:** independent review thread (did not write the code, did not change or merge the PR).
- **Result:** **0 Critical, 0 High, 0 Medium, 2 Low, 4 Info. Clear to merge once CI is green.** At `9ae3b77` the "Standards · Architecture · Localization" check failed; that is the author's to fix, not a security issue.

## In plain words (for Tamer)

The new Reports page is safe. Each Excel file can only be downloaded by someone who already holds that area's "export" right, the files are built from the same checked reads as the screens, and the three pay reports (payroll summary, social security, salary changes) stay closed to anyone without the salary viewer role, HR manager included. The Excel files cannot carry hidden formulas. Two small optional hardening points were passed to the build thread.

## What was checked [V]

| Area | Finding |
| --- | --- |
| Gate per report | `app/reports/[report]/route.ts` reads `GET /session/me` on the server and refuses unless the person holds the report's export permission (`employment.export`, `attendance.export`, `leave.export`, `payroll.export`, `compensation.export`). The page list (`reportsFor`) and menu use the same table. Unknown report ids get 404. |
| Salary rule (owner, 3 Dec) | `payroll.export` and `compensation.export` start with `payroll.` / `compensation.`, so `isSalaryBearing` is true and `withSalaryRule` (apps/api/src/identity/salary-permissions.ts) removes them from any session without `compensation.salary.read`. Without the salary role the three pay reports are not listed, the pay-run picker is not read, and a typed URL is refused. The API reads behind them (`/payroll/runs`, `/payroll/results/*`, `/compensation/adjustments`) are themselves salary-bearing, so the API refuses too. |
| Reads as the user | Every figure comes from `apiOutcome` with the signed-in person's session; the portal has no credential of its own. People and time reports also call the API's own export endpoint first (`/employments/export`, `/attendance/export`) as a second check. |
| Per-person reads (IDOR / cross-org) | `/people/{id}/profile` is read only for person ids taken from the tenant's own employment list, URL-encoded, and the API checks each read. No id from the browser reaches a profile read. |
| Input into API paths | Department and pay run must be UUIDs, dates must be strict `YYYY-MM-DD` real dates, periods have a maximum length; all checked before any read. |
| Excel writer (formula / CSV / XML injection) | Own writer `reports/xlsx.ts`. Text is written only as inline strings (`t="inlineStr"`), never as a formula cell, so a name starting with `=`, `+`, `-` or `@` stays text. Numeric cells are written only after a strict number regex or as a computed date serial. All text, sheet names and filter names are XML-escaped; characters XML cannot carry are dropped. No CSV is produced. No links, macros or external references. |
| File name | `Content-Disposition` name is built only from the fixed report id and validated dates (`munaxa-<id>-<date>.xlsx`): no header injection. `Cache-Control: no-store, private` and `nosniff` are set. |
| Redirects | Refusals send a 303 to the fixed relative path `/reports?...` with encoded internal codes; the page shows only allow-listed problem codes. No open redirect. Errors never leak details. |
| Personal data | Leave reasons are not copied into files. Claims show amounts already visible on the claims screen. |

## Findings

**L-1 Low - downloads are plain links with no same-site check or limit.** Another website could make a signed-in HR admin's browser start report builds (each can mean hundreds or thousands of API reads, e.g. two per payroll result, up to 1,000 profile reads for headcount). The other site cannot read the file. Suggested: refuse when `Sec-Fetch-Site` is `cross-site`, and/or allow one build at a time per person. [R]

**L-2 Low - leave and claims reports have no API-side second check.** `leave.export` is not enforced anywhere in the API, unlike the people and time reports, which probe the export endpoints. The portal check is server-side, so the gate holds; a comment or probe would keep the pattern consistent. [R]

**I-1 Info** - an export right waiting on two-step verification shows "not allowed" instead of "use two-step verification".
**I-2 Info** - headcount reads the whole people register and up to 1,000 full profiles into the portal server just to count gender and nationality; only counts are written.
**I-3 Info** - the export right is a convenience gate: the same rows can be read screen by screen with read rights (by design, matches the module exports).
**I-4 Info** - salary-change amounts use a plain decimal column, not the currency's decimals (display only).

## Hand-off

Findings sent to the build thread "Add HR reports to Work as Excel" on 7 Dec ~20:40 UTC. Lows are optional. The reviewer did not merge munaxa-work#127. Not deployed (Testing off).
