# School admin on Munaxa's own map (2 Dec 2026)

Owner decision: Tamer chose "Yes, include the new map" on a decision card at 07:13 UTC, before this
Testing start. munaxa-school#50 (417c7de) makes the office Live buses map and the phone apps load
Munaxa's own map from `https://maps.munaxa.com` (built-in default; no setting needed). The map host
was published the same morning (report 2026-12-01-munaxa-maps).

- School admin (-nonprod, tag `testing-417c7de-nonprod`): `sha256:d0a0b0ea690335b815cd6f3f1d39cf00489e0d4885d1df4371bf9360b129648b`,
  publish run 46830274038, concluded success [V log].
- Only the admin app changed in #50 (plus mobile, a test and the lockfile), so School api and migrate
  stay at ccba295.
- Expected changes: `module.school_admin[0]` task definition replaced. 1 change, nothing else.
- The automatic shutdown was armed first (P 13:10 UTC, S 13:40 UTC) through the root connector [V].
