# Work demo starter data

Date: 30 Nov 2026. Requested by Tamer (19:00 UTC): "For munaxa work, do as docs when you fill with
starter data like demo data." The Docs counterpart is munaxa-docs `seed:demo` (report
`2026-11-25-docs-demo-starter-configuration`).

**Status: DONE in the repository. munaxa-work#80 merged `da09a04`. Nothing was published, applied
or run in AWS.** Loading it into Testing is a separate step that needs the owner's yes (section 6).

## 1. Starting point

Work already had a Docs-style loader (MW-004, `tooling/testing-data/load-synthetic.mjs`). It is
opt-in, limited to local and Testing hosts, writes through the Work API, and has a Testing
task (`work-demo-loader`, platform `infra/aws/stack/work-demo.tf`). Its data is deliberately
artificial ("Alfa Synthetic", "Synthetic HR", NATO-alphabet names). So the gap was the data itself,
not how it is loaded.

## 2. What was built

A second dataset for the same loader: `--dataset demo`. The default stays `synthetic`, and it
behaves exactly as before. The reviewer confirmed that all 285 write requests are byte-identical to
main.

```sh
node tooling/testing-data/load-synthetic.mjs --dataset demo --dry-run
node tooling/testing-data/load-synthetic.mjs --dataset demo
```

| Area         | What the demo company gets                                                                                               |
| ------------ | ------------------------------------------------------------------------------------------------------------------------ |
| Organization | Munaxa Demo Company (JO, JOD); Management, Human Resources, Finance, Sales, Operations, IT; 14 positions with budgets |
| Calendar     | Working week Sunday to Thursday (`company-week`), 2026 fixed-date holidays; an existing tenant calendar is left alone    |
| People       | 24 employees, Jordanian names (en/ar), hired 2016 to 2026, active, 40-hour open-ended contracts, manager for everyone   |
| Leave        | Annual (14 days, 21 after 5 years, 1 approval) and sick (14 days, no approval); 2026 balances; 3 approved sick records, 3 annual requests waiting for managers |
| Attendance   | Office hours 08:00 to 16:00, Sunday-to-Thursday schedule, everyone assigned                                              |
| Pay          | Basic salary, housing (20%) and transport (40 / 100 JOD) allowances on one plan                                         |
| Payroll      | Jordan payroll profile per job (resident, Jordanian, private-sector SSC), monthly group, December 2026 period open     |

Also added:

- The client now waits out HTTP 429 using `Retry-After`, up to 5 times. The API allows 1,000 calls a minute per person, and a run makes more than that.
- The loader refuses a tenant that already holds the other dataset's pay plan, before any write (exit 2). Two tenant-wide pay plans make every salary `plan_assignment_ambiguous`.

Files (munaxa-work `tooling/testing-data/`): `demo-company.mjs`, `demo-dataset.mjs`,
`employee-steps.mjs`, `calendar-steps.mjs`, `fake-demo-routes.fixture.mjs`, `load-demo.test.mjs`;
`load-steps.mjs`, `load-synthetic.mjs` and `work-client.mjs` were generalised; README section "The
demo starter company".

## 3. Safety (same as Docs)

- **Never automatic.** It runs only when someone passes `--dataset demo`.
- **Hosts.** The same target guard as before: localhost or `*.test.munaxa.com` only. Production is refused even with confirmation.
- **Write path.** Writes go through the Work API as a signed-in administrator, with the same validation, audit and RLS as the admin screens. No SQL, migration, infrastructure or secret change.
- **Repeatable.** Every record is checked before it is created; `--dry-run` writes nothing, and a second run creates nothing.
- **No real personal data.** The people are invented, every e-mail is at `example.test`, and no identifiers are generated.

## 4. Evidence

- **Tests.** `node --test "tooling/**/*.test.mjs"`: 89/89 pass. CI on munaxa-work#80 at `452f996` is all green (Lint, Typecheck, Test, Build, Standards, Product isolation, Images, Mobile).
- **Real end-to-end run.** The API was built from `346ca8b` and run against PostgreSQL 16 with the production role split: migrations and `runtime-grants.sql` as `work_owner`, the API as `work_app` (NOBYPASSRLS), and the tenant from `bootstrap-tenant.mjs`.
  - dry run: `402 to create`, no writes
  - run 1: `Done: 435 created, 0 already present.`
  - run 2: `Done: 0 created, 409 already present.`
  - database: 7 units, 14 positions, 24 people, employments, contracts and Jordan profiles, 23 reporting lines, 48 entitlements, 72 recurring pay lines, 6 leave requests (3 approved, 3 pending approval)
  - December 2026 payroll calculation: 24 results, 0 exceptions; gross JOD 33,110.000; SSC and income tax lines on each payslip
  - synthetic alone on a clean tenant: `185 created`, then `0 created`; demo on that tenant was refused with exit 2
- **Independent review.** `2026-11-30-work-demo-starter-review`, at `688e476`: no Critical, no High, 1 Medium, 5 Low.
  - M-1: fixed in `893f9dd`. The annual policy now allows 365 days of back-dating, so a load after 13 Dec 2026 still completes. Re-verified on the real API.
  - L-2 and L-5: fixed in `452f996`.
  - L-1, L-3 and L-4: kept as they are.
  - Dates stay fixed rather than relative to the run day. Relative dates would raise new leave requests on every day the loader runs. For 2027 or later, pass `--period` with the current month.

## 5. Findings in the product (not changed here)

- **F-1** Compensation accepts only `[a-z0-9-]` payroll treatment codes, so the Jordan pack's
  dotted classes (`jo.fixed_allowance` and the rest) cannot be set; only `basic` has an alias.
  Allowances therefore show "classify this component" on payslips (taxed and included in SSC, which
  is right for fixed housing and transport allowances). Fix: accept the dotted codes or add aliases.
- **F-2** A second `POST /payroll/runs/calculation` for a period with an active run answers 500
  (`payroll_run_active_idx` unique violation) instead of a 409.
- **F-3** An activation back-dated to the start date loses to the draft record written at creation, so `statusOn` reads `draft` on every later date. Payroll then silently leaves the person out (0 results, 0 exceptions). An admin who back-dates a hire hits this too. The loader activates effective now.

## 6. Applying to Testing (owner decision, not done)

1. **Image.** A Work api image built from `da09a04` or later, pinned in `nonprod.tfvars` (platform PR, owner apply).
2. **Secret.** A new one-run secret `munaxa-nonprod/work-demo-loader/munaxa-group`. The previous one is scheduled for deletion on 7 Dec.
3. **Run.** In an armed Testing session, run the existing `work-demo-loader` task with a command override adding `--dataset demo`: dry run first, then the real run.
4. **Open question.** If the Testing Work tenant (`01a22667-...`) already holds the synthetic set, the demo load is refused there. We would then need either a fresh organisation and tenant, or a cleanup. This was not checked because the AWS connector's sign-in had expired.

Each step needs Tamer's yes; nothing above is authorised by this report.
