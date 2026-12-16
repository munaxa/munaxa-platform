# Work admin: Attendance corrections filters and page numbers (16 Dec 2026)

**Owner ask (Tamer, 06:50 UTC, during the Testing test of Work 7fc2156):** "In attendance/corrections
should have filter and it only show 50 records, there is no pages number".

**Result:** munaxa-work#174 MERGED `56d0883` (all 5 checks green). No migration, no role change, no mobile app change.

## What was found [V]

- **Attendance > Corrections tab** (`apps/admin/src/attendance/corrections-view.tsx`) already had
  filters (Employee, State, Kind) and ten rows a page with page numbers since 10 Dec (work#152).
  It had **no date filter**, because the corrections search in the API had none.
- **The list that showed 50 records with no page numbers and no filters is the "Corrections"
  section on a person's day page** (`/attendance/days/<person>/<date>`, opened by Review/View).
  It read `/attendance/corrections?employmentId=…&page=1&size=50`: the person's first 50 corrections
  from **every** date, shown as "50 / N", with a note that the list was not limited to the day.

## What changed [V]

1. **API** `GET /api/v1/attendance/corrections` takes `fromDate` and `toDate` (the attendance date
   the correction is about, inclusive). A value that is not a real calendar date is dropped, so a
   hand-edited address lists everything instead of failing. Same SQL helper as the other
   attendance searches (`withDates`), tenant-scoped as before; same permission (`attendance.read`).
2. **Attendance > Corrections**: a From/To date box beside Employee, State and Kind, in the shared
   filter row and table style (tinted header, rounded white panel, drag column widths). Ten a page
   with page numbers, unchanged.
3. **Day page**: the Corrections section shows **only that day's corrections**, with a link
   "All of this person's corrections" that opens Attendance > Corrections filtered to the person
   (filters and page numbers there). The old "shown for this employment, not only this date"
   note is removed (English and Arabic).
   Side effect: the day page's "waiting requests" box now shows only that day's waiting requests;
   other days' waiting requests are approved from the Corrections tab rows, as before.

Tests: `search-filters.test.ts` (dates pass, invalid dates dropped), `direct-correction.test.ts`
(search by date window), admin `register.test.tsx` and `api.test.ts` updated.

## Other admin lists with the same "first 50, no page numbers" pattern [V] (not changed)

These read `page=1&size=50` and show no page numbers. They are separate screens, not one shared
component, so they were left as they are (only Corrections was in scope):

- Leave: requests, and on a person's leave page balances, ledger, entitlements, adjustments, requests
- Payroll: runs, periods, a run's results, accounting lines, payment instructions; Reports page runs
- Loans list; Letters requests and issued letters
- Performance (goals, reviews, calibration, feedback, cycles, set-up lists); Career (paths, plans,
  pools, succession); Workflow (definitions, instances, approval groups, pending and decided)
- Audit lists (identifier disclosures, pay adjustments, leave adjustments)

[R] If the owner wants it, the same fix (page numbers, and filters where they fit) can be applied
list by list; the most used are Leave requests, Payroll results and Loans.

## Also asked in this thread

06:56 and 07:01 UTC the owner asked for Late, Early leave and Missing punch marks on the
employee's own attendance using the grace minutes HR sets. That is a different job and was handed
to its own thread ("Mark late and early leave in my attendance").

## Status

- [V] munaxa-work#174 merged to main `56d0883` at 07:11 UTC 16 Dec.
- [V] Testing images for `56d0883` published 07:33 UTC. The scheduled deploy had not run since
  05:16 UTC, so the Testing deploy workflow was started by hand: run 49746014008 succeeded
  (~08:00 UTC, 11:00 Amman). Work on Testing now runs `56d0883`; no Approve, migration or role
  reseed needed.
