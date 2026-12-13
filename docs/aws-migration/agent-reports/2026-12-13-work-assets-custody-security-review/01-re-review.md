# Re-review: L-1 and L-2 fixes (munaxa-work#159 `db67f67`)

- Date: 13 Dec 2026. Read-only. Nothing merged in munaxa-work, nothing deployed.

## Result

**L-1 and L-2 are fixed. 0 open Critical, High, Medium or Low.** Info I-1 to I-5 stay as written; one new Info (I-6).

| Finding | Status |
| --- | --- |
| L-1 "Holds now" could miss items | **[V] Fixed.** `custodyOf()` now makes its own `openOnly=true&pageSize=200` read for "Holds now" and a separate 50-row history page; both show "X of Y shown" when cut. Asset tags come from the clearance blockers first, then one asset read per remaining item, with no cap of 20. The clearance read moved inside `custodyOf()` and is still returned on the record. |
| L-2 boundary test and comments | **[V] Fixed.** The test now asserts that `assets.open-custody` uses `AssetsPermissions.custodyRead` and that `openPage` filters `c.state = 'open'`. New behaviour tests check that returned custody is left out and that `pagedFrom({ pageSize: 1000 })` gives 200. The comments in the repository, ports, permissions and controller, and the OpenAPI text, are updated. |

## New Info

- **I-6** The profile now reads each untagged asset one at a time, with no cap. A person holding many items not in the clearance list (for example a long returned history) can mean up to about 250 asset reads per profile load, which could hit the per-user API rate limit. Optional: a batch asset read by ids, or a cap on history tags.

## CI

At `db67f67` the long jobs were cancelled because a newer commit was pushed (`e436d7d`, part 6a). On `e436d7d`, Standards · Architecture · Localization failed at the time of this check. That commit is outside this review; the builder thread was told.
