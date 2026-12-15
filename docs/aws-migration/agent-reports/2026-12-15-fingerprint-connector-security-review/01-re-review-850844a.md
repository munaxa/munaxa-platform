# Re-review at `850844a` (15 Dec 2026)

munaxa-work#170, commit `850844a` ("split sends by body size; unmatched cap keeps updating listed numbers").

- **L-6 closed.** The connector now builds each request until its JSON reaches 90 KB, with at least one item per request (`underBodyLimit`). It does this for punches (still at most 200) and for device users (still at most 300), so Work's 100 KB limit is never reached. The queue cursor advances only past readings that were actually sent. Connector tests: 30/30 pass, including 200 Arabic readings.
- **Cap note closed.** `noteUnmatched`'s `insert ... select` now also runs when the number is already listed for that key, so numbers already on the list keep their last-seen time and counts at the 2000 cap. New numbers past the cap are still not listed.

Status after this re-review: **0 open Critical, High or Medium. One Low is open: L-4, no fresh sign-in to make a key, an owner residual.** I-1 to I-5 stay as Info.
