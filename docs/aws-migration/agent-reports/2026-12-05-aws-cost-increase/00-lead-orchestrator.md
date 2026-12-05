# Why the AWS month-to-date cost went from about US$6.8 to US$8 (5 Dec 2026)

Owner question (5 Dec, 16:58 UTC): "Check the cost, why it increased from 6.8 to 8 while I didn't use AWS?"
Read-only investigation of account 229251310592 (Cost Explorer plus live resource listing at about 17:05 UTC).
**Nothing in AWS was changed.**

Labels: [V] verified, [E] estimated, [R] recommended, [O] owner action.

## Short answer

Nothing unexpected is running and nothing was used outside Munaxa's own Testing setup [V].
The rise is not new usage. Cost Explorer posts each day's charges with a delay of up to about 24 hours,
so the US$6.8 figure was the total up to 3 December plus part of 4 December. The rest of 4 December and
the first hours of 5 December arrived afterwards and brought the total to about US$8.00 [V]:

* about US$0.79 of "standing" charges that AWS bills every day even when Testing is off
  (stored app images, secrets, encryption keys, the stopped test database's disk and backups), and
* US$0.50 for the monthly fee of the new DNS zone `testing-edge.munaxa.com`, created on 3 December for
  automatic Testing updates and billed on 4 December.

Testing itself was off all of 4 December (no containers, load balancer or database server billed that day) [V].

## December so far, per day (Cost Explorer, US$, unblended, estimated) [V]

| Day | Total | What drove it |
| --- | ---: | --- |
| 1 Dec | 2.28 | Testing running part of the day (containers 0.63, load balancer 0.11, public IPs 0.21, database 0.21) + DNS zone `nonprod.munaxa.internal` monthly fee 0.50 + standing charges |
| 2 Dec | 1.36 | Testing running a few hours + standing charges |
| 3 Dec | 2.86 | Testing running most of the day for the owner test (containers 1.29, public IPs 0.42, load balancer 0.22, database 0.27) + standing charges |
| 4 Dec | 1.29 | **Testing off.** Standing charges 0.79 + `testing-edge.munaxa.com` zone monthly fee 0.50 |
| 5 Dec (partial) | 0.21 | Standing charges for the first hours only; today's Testing run (started about 15:45 UTC) is not in Cost Explorer yet |
| **Total** | **about 8.00** | |

Sum of 1 to 3 Dec is 6.50; with part of 4 Dec posted that is the US$6.8 the owner saw.

## Standing charges when Testing is off (about US$0.79 a day, about US$24 a month) [V]

| Item | Per day | Per month [E] | Why it exists |
| --- | ---: | ---: | --- |
| Container image storage (ECR, 15 repositories) | 0.27 | about 8 | Every new app build is stored so Testing can update and roll back |
| Secrets Manager (20 secrets) | 0.25 | about 7.4 | Database and app passwords for the five products |
| KMS (7 keys) | 0.13 | about 3.9 | Encryption keys (state, logs, database, signing) |
| Test database disk and backups (RDS, server stopped) | 0.14 | about 4.2 | Keeps the test data while the server is stopped |
| S3 (state, maps) | under 0.01 | under 0.2 | Terraform state, map tiles |
| Route 53 (2 zones) | monthly | 1.00 | Charged once a month per zone, on the first day of use |

ECR storage has grown from US$0.06 a day (25 Nov) to US$0.27 a day (4 Dec) because every merged
change publishes new images (about 107 GB listed, migration images are about 0.7 GB each). Lifecycle
rules are in place on all 15 repositories (keep the last 30 Testing images and 20 release images,
delete untagged after 7 days), so this will level off, at roughly US$10 to 15 a month at the cap [E].

## What is running right now (about 17:05 UTC) [V]

* Testing, started today about 15:45 UTC by the thread "Set up Work test employees and data" and planned
  to stop about 20:25 UTC: 10 container services (1 task each), 1 load balancer `munaxa-nonprod`
  (created 15:50 UTC), test database `munaxa-nonprod-pg` (db.t4g.micro, running), 2 public IPs.
* No EC2 servers, no NAT gateways, nothing in any other AWS region (all 17 regions checked).

While Testing is up it costs about US$0.20 an hour on top of the standing charges [E], so today's run
of about 4.7 hours will add about US$1 that shows in Cost Explorer tomorrow.

## How to keep it low [R]

1. Keep Testing off when nobody is testing (already the rule); each hour on is about US$0.20.
2. The standing charges (about US$24 a month) are the price of keeping Testing ready to start in minutes.
   They stay well under the US$50 budget.
3. Expect about US$1 to appear tomorrow for today's Testing run, and US$0 to 0.5 a day of rise on days with no Testing.

## Evidence

* `ce:GetCostAndUsage`, daily, 25 Nov to 5 Dec, grouped by SERVICE and by USAGE_TYPE.
* ECS ListServices/DescribeServices, RDS DescribeDBInstances, ELBv2 DescribeLoadBalancers, EC2 instances,
  NAT gateways and addresses, Route 53 ListHostedZones, Secrets Manager ListSecrets, KMS ListKeys,
  ECR DescribeImages and GetLifecyclePolicy; EC2/NAT/RDS/ELB in all 17 enabled regions.
