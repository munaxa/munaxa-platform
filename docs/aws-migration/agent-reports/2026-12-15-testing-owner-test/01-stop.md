# 01: Testing stopped (15 Dec 2026)

Owner 16:05 UTC (19:05 Amman): "Stop testing".

| Step | Evidence | Result |
|---|---|---|
| Testing down | [run 49584624381](https://github.com/munaxa/munaxa-platform/actions/runs/49584624381) | Success (Testing down + Stop the database) |
| H-20 disarm | connector: DeleteSchedule on this session's P and S only | `...-p-20261215t1700` and `...-s-20261215t1730` deleted; only `...-daily` remains |
| Check | connector: ECS, ELB, RDS | 0 services, 0 tasks, no load balancer, database stopped |

Testing is DOWN. The `sync.munaxa.com` rule 48 goes with the load balancer and comes back at the next start.
