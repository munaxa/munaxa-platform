# Addendum 01: planned announcements go out on time (8 Dec 2026, 22:00 UTC)

**Owner ask:** after hearing that "Send later" went out at the first read after its time, Tamer asked whether a timer costs money (answer: no) and said "Yes" (21:31 UTC).

**Built:** munaxa-work#140 MERGED `82fd740`, all CI jobs green.

- The Work API checks once a minute (an in-process interval). No new AWS service and no extra cost.
- It asks the database which companies have a planned announcement due, through one function, `app_announcement_due_tenants()`.
  - The function is owned by a new role, `work_announcement_scheduler`, which cannot log in, has no special rights and reads only planned announcements.
  - It returns company identifiers only, and "due" means the database's own clock.
  - This follows the existing membership resolver pattern (ADR-0077).
- Each company is then checked against its licence (a suspended or ended company sends nothing). Its announcements are released as a machine, never as a person, at most 20 at a time, oldest first, and the push goes out.
- Several API copies are safe: only one of them can release a given announcement.
- The release before every read stays, so lists are always right.
- While Testing is off nothing is sent. The first check after it starts sends what is due.
- ADR-0097 amended; DEVELOPMENT.md role table updated.

**Checks**

- New unit tests cover each company being released as its own machine, a refused licence, one failure not stopping the next company, the database being down, and no overlapping checks.
- The migration was run locally on Postgres 16 over all migrations:
  - the app role reads 0 rows of announcements directly, but the function returns only due companies, oldest first, and never future ones;
  - a role without the grant is refused;
  - the batch of 20 works;
  - FORCE row-level security is still on.

**Security review (independent agent, before merge):** 0 Critical, 0 High.

- **Fixed:** M-1 the check skipped the licence gate; L-1 the function took a caller-supplied time (now `now()`); L-2 unbounded release and pushes (now 20 per release, `skip locked`); L-3 fixed company order (now longest waiting first, with a due index).
- **Info, not changed:**
  - The integrations object is now exported from the identity module to the announcements module. It is in-process trusted code.
  - The scheduler's policy shows planned rows, which is wider than due rows, but the function returns identifiers only.

**Deploy:** one more migration (`20261209090000_announcement_schedule`), applied by CD like the others. The migration role already has CREATEROLE (it created `work_membership_resolver`).
