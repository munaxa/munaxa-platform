# Work self-service portals, team-scoped leave and working-week leave (29 Nov 2026)

**Result: built in the repository and nothing deployed.** This fixes walkthrough findings C-2 (employees and managers have nothing to use), H-4 (managers see and approve leave across the whole company) and M-1 (leave needs hidden setup steps). An independent security review found no Critical or High issues. All of its findings that needed a change are now fixed, the last two (L5, L7) in a follow-up. The portals can be added to the Testing stack (code only), but they only appear there once their images are set. No AWS, DNS, secret or Testing change was made.

| Repository | PR | What |
|---|---|---|
| munaxa-work | [#66](https://github.com/munaxa/munaxa-work/pull/66) | **Merged** as `2ac0fb4`. Portals, own and my-team leave routes, the M-1 working calendar, fixes from the security review, portal Dockerfiles |
| munaxa-platform | [#235](https://github.com/munaxa/munaxa-platform/pull/235) | **Merged** as `f82624e`. Portal services on the Work host, behind their image digests, plus this report |
| munaxa-work | [#69](https://github.com/munaxa/munaxa-work/pull/69), **merged** `5f7057d` | L5 and L7 closed, and the portal home page now gets the session refresh |
| munaxa-platform | [#238](https://github.com/munaxa/munaxa-platform/pull/238) | `WORK_PUBLIC_ORIGIN` for the portals, and this update |
| munaxa-work | [#71](https://github.com/munaxa/munaxa-work/pull/71) | My payslips in the employee portal, with the Jordan Social Security and income tax explanation |
| munaxa-work | [#64](https://github.com/munaxa/munaxa-work/pull/64) (lead thread, merged `f390bfa`) | Declares `leave.read-team` and `leave.approve-team` and gives them to the manager persona |

Source: the walkthrough report, [2026-11-29-work-new-customer-walkthrough](../2026-11-29-work-new-customer-walkthrough/).

## What a customer gets

- **Employee portal (`/me` on the Work host).**
  - Shows the reader's own profile and line manager, their balances in hours, and their requests with each request's state.
  - The reader can ask for leave (the request is raised and submitted in one step) and withdraw a request.
  - English and Arabic, with right-to-left layout and the correct `lang` and `dir`.
  - Can be installed on a phone, with its manifest scoped to `/me`.
- **Manager portal (`/team`).**
  - Shows the manager's direct reports, their pending requests with the approval chain, and recently decided requests.
  - The manager can approve or reject with a comment.
  - A manager never sees the requester's own words, reason code or attachment.
- **Clear access messages.**
  - "Not signed in", "signed in but not a member", "no permission" and "Work unavailable" are four different messages. This fixes walkthrough H-3.
  - Sign-out is a POST.
  - An expired session refreshes silently.
- **Leave without hidden steps (M-1).**
  - A company states its working week and public holidays once, on an organization calendar. Leave is then counted against that calendar.
  - No attendance policy and no per-employee schedule are needed.
  - The walkthrough's request (Sunday 6 to Saturday 12 December, with a Sunday to Thursday week) counts as 5 days.
  - If something is missing, the refusal says what to do:
    - `no_working_week`: set a working week or a schedule;
    - `working_week_needs_contracted_hours`: record weekly hours on the contract.

## How access is decided (H-4)

- **No route takes an employment id from the caller.**
  - "Me" comes from the authenticated membership. Identity resolves it to the primary employment (`identity.primary-employment-for-membership`).
  - "My team" is the active direct reports on the primary line as of today. Employment supplies them (`employment.search`), and the list is filtered again and excludes the caller.
- **Every cross-module read runs under its own bounded service grant.**
  - The grants are `identity.employment-link.read`, `employment.employment.read`, `people.person.read` (names only) and `organization.calendar.read`.
  - Any failure counts as nobody, never as everybody.
- **New routes.**
  - `me/leave/*` requires `leave.read-own` or `leave.request-own`.
  - `my-team/leave/*` requires `leave.read-team` or `leave.approve-team`.
  - A request belonging to someone else answers 404, the same as an identifier that does not exist.
- **Existing rules still apply.** Self-approval is still refused. An HR administrator keeps tenant-wide `leave.approve` through the register.

## Independent security review (subagent, read-only)

The verdict was **no Critical and no High findings**.

| ID | Finding | Status |
|---|---|---|
| M1 | A blank attachment reference counted as "has an attachment", so an employee could get auto-approved on a type that requires one | **Fixed.** The check now uses the trimmed value. An employee's own request carries no reference: such leave goes through HR until Documents can verify the file. |
| M2 | The team view still showed the reason code and attachment reference, which are close to health data | **Fixed.** The team view is now an allow-list. |
| L1 | Response timing could reveal whether a request id exists | **Fixed.** The team is read before the request. |
| L2 | An employee can submit or withdraw a request HR raised for them | Left as designed: it is their own leave. |
| L3 | Self-approval compares users, not people (secondary employment) | Pre-existing in `decision.use-case.ts`. Not changed. |
| L4 | Text from the address bar was shown in the failure banner | **Fixed.** Only known catalogue keys are shown. |
| L5 | The refresh redirect uses the Host header and the request protocol | **Fixed (follow-up).** Every redirect is built from `WORK_PUBLIC_ORIGIN`, which `@work/config` accepts only as a bare http(s) origin, and the stack sets it to the Work host. Checked with `next start` and a forged `Host: evil.example`: the redirect went to the configured origin. Local runs without it keep the strictly checked Host. |
| L6 | The calendar could stand in for an Attendance outage; the grant label was wrong | **Fixed.** An outage still refuses with `no_working_pattern`. The grant is now labelled `leave.count-working-days`. |
| L7 | The tenant cookie is not `__Host-` | **Fixed (follow-up).** It is now `__Host-munaxa_work_tenant`, set by the admin and read by both portals. A browser holding the old cookie chooses its organization again. The API still checks membership. |

After Work #65 merged, both portals were rebased onto it and given the admin's response headers (Content-Security-Policy, frame denial, HSTS in production) on every path. Their Next config is now `next.config.mjs`, because the production image has no TypeScript compiler to load `next.config.ts`. Checked locally with `next start`: `/me` answers 200 with the headers.

The L5 check also found a bug: under a base path the middleware's catch-all matcher did not match the portal home page, so a visitor whose session had lapsed saw the signed-out page there instead of being refreshed. The matcher now includes `/` as well.

## Testing stack (munaxa-platform #235, code only)

- **Two services, `work-employee-portal` and `work-manager-portal`.**
  - They exist only when `images.work_employee_portal` and `images.work_manager_portal` are set.
  - ALB rule 46 serves `/me` and `/me/*`; rule 47 serves `/team` and `/team/*`. Both are on the Work host only.
  - work-api admits their security groups.
  - The backstop and the session cleanup scale them in once they exist.
- **Without the images, the plan does not change.**
  - `tests/work-portals.tftest.hcl` covers this. `terraform test` passes all 138 tests, using a mock provider and making no AWS call.
  - So no pending `expected-changes.json` intent is affected.
- **Still to do before they run in Testing:**
  1. Add the ECR repositories `munaxa-work/employee-portal` and `munaxa-work/manager-portal` to the bootstrap `image_repositories`. This is a bootstrap change and an owner-approved apply.
  2. Add the portals to the Work CI image job and to the publish workflow. Their scan would need the Testing-only D-SSL exception widened, which I did not do. This can follow once OpenSSL 3.5.10 is published, or after a separate owner decision.
  3. Set the two digests in a Testing pin PR and get approval for that apply.

## My payslips (munaxa-work #71)

This was asked for after the Jordan payroll engine landed (munaxa-work #68).

- **What the employee sees.** Their own finalized payslips appear at `/me`. Each payslip page shows the totals and every line.
- **How statutory lines are explained.** Each one shows the Jordan pack's explanation in the reader's language, the wage subject to Social Security, and both rates.
- **The employer's share** is labelled as paid by the employer, outside net pay.
- **Access.** The routes are `GET /api/v1/me/payroll/payslips` and `.../payslips/:id`, behind `payroll.read-own`, which the Testing employee persona already holds.
  - "Me" is resolved on the server.
  - Someone else's payslip, or one not yet finalized, answers 404.
- **An independent security review found no Critical, High or Medium issues.** Four Low points were fixed before merging:
  - ownership is now checked before the payslip is assembled;
  - the list re-checks ownership instead of trusting the store filter;
  - the list no longer reads every line of every payslip;
  - the employee view is narrower: no internal ids, digest or raw warning codes.
  - The fifth point, rate rounding, needed no change: rates are whole basis points.

## Owner steps before the portals run in Testing

These need the owner, so they are not done here:

1. **ECR repositories.** Add `munaxa-work/employee-portal` and `munaxa-work/manager-portal` to the bootstrap `image_repositories`, which also widens the Work publisher. This is a bootstrap change and an owner-approved apply.
2. **D-SSL exception.** The portal images' scan would need the Testing-only D-SSL OpenSSL exception widened to them before they can join the Work CI image job and the publish workflow. I did not widen it. The alternative is to wait for OpenSSL 3.5.10.
3. **Testing pin.** Set the two image digests in a Testing pin PR and approve that apply.

## Mobile screens

**Not built here.** The Flutter app needs a native sign-in through Identity (a PKCE client for a mobile app), and Identity does not have one yet. The lead thread is taking that client on as part of its Identity work. Until then the installable employee portal works on phones.

## Evidence

- munaxa-work tests, with Postgres, at the head of #66:
  - leave: 93 tests;
  - organization: 159 tests;
  - API: 1,222 tests in 111 files;
  - each portal: 15 session tests.
- Lint, typecheck, format, standards, architecture and localization checks all pass.
- `next build` succeeds for both portals.
- The OpenAPI document was regenerated: 12 new self-service paths.
- **Local smoke test.** The employee portal production build answers `/me` with 200 and `Cache-Control: no-store` when signed out. It shows "Sign in", with `returnTo` limited to `/me`.
- **Not done:** a full browser walkthrough with a signed-in Identity session.
