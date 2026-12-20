# 20 Dec 2026, 06:18 UTC: operator address updated, session re-applied

- Owner asked how to change the address allowed to open Control (operator-test.munaxa.com). Answer:
  GitHub -> munaxa-platform -> Settings -> Environments -> `aws-nonprod-session` -> secret
  `OPERATOR_CIDRS` (at most three, comma-separated, never `0.0.0.0/0`), read only at `up`
  ([OPERATOR-ACCESS.md §5](../../../../infra/aws/OPERATOR-ACCESS.md)).
- [O] Owner updated the secret, then said "Rerun".
- [V] `up` re-run [50590347953](https://github.com/munaxa/munaxa-platform/actions/runs/50590347953)
  (same hard_stop_utc 11:30): success. ALB rules 30 and 31 now carry 2 source addresses (values not
  read into this report); rule 39 still refuses everyone else. 13 services still running; stop time
  unchanged (14:30 Amman).
