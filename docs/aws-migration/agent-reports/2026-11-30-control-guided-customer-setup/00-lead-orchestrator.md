# Control made usable for a non-technical operator (30 Nov 2026)

**Asked by:** Tamer, 30 Nov 2026 12:54 UTC: "In Control when I add a customer then want to link a tenant, it's
difficult to know the tenant identifier. Also I have trouble understanding Control itself and what plan,
subscriptions and deployment are."

**Outcome:** DONE in repo. munaxa-control#25 squash-merged `8f3e50c` (30 Nov 13:31 UTC, CI green, independent review with nothing above Low open). Nothing deployed, AWS untouched.

Labels: **[V]** verified, **[R]** recommended, **[O]** owner action required.

## 1. Walkthrough as a new operator (before)

Control API and portal run locally from main (`3fe205f` plus control#24), PostgreSQL 16, an operator token
minted like Identity's, three deployments, four published plans, and two Docs organisations and one Work
organisation reported to Control as products do. Screenshots: `screenshots/before-*.png`. **[V]**

| #   | What the operator met                                                                                                                                                                                                                         |
| --- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| W-1 | New customer asked only for name, legal name, an ISO country code and email, then dropped the operator on a page with four unrelated forms (new School tenant, reported tenant, link by identifier, close) and no order to follow.            |
| W-2 | The reported-tenant list showed `Munaxa Work — unnamed · 0193a1b2-…-2f6c8d9e0b33 · work-nonprod · last seen …`: the identifier was still the thing to recognise. Work reports no name.                                                         |
| W-3 | The manual form asked for "Tenant identifier", "Delivery: SaaS" and "Deployment", with the warning "never invent one".                                                                                                                       |
| W-4 | A subscription was started on a separate form, choosing a "Plan version" such as "Docs Standard v1", with "Start as: Paid term".                                                                                                             |
| W-5 | No page explained customer, tenant, plan, plan version, subscription, deployment, activation or credential. The rail listed all eight sections equally; Deployments, needed once by engineers, sat beside Customers.                         |
| W-6 | Customer cards printed the tenant identifier and subscription ids; statuses read "Past due", "Expired".                                                                                                                                      |
| W-7 | A refused form emptied every field (React's form action resets the form even when the API refuses).                                                                                                                                          |

## 2. What changed (munaxa-control#25)

**One step for a whole customer.** `POST /admin/customers/setup` and `POST /admin/customers/{id}/apps` create
the customer, link its Docs and Work organisations (picked from what the products reported), ask for its school,
and start a subscription for each, in **one database transaction**: a refusal anywhere leaves nothing created.
Each step is the same service call as before, with the same checks and audit entries; existing routes are
unchanged. Same permissions as `POST /admin/onboardings`. **[V]**

**Portal.**

- New customer is three steps: about the customer (country chosen from a list), tick the apps, pick each one's
  organisation **by name** (or describe the school; its code is filled in from the name), choose a plan by name
  with its price and trial, or decide later. One button. With no app ticked it is the plain create, as before.
- Customer page: an **Apps** section in plain words ("Plan Docs Standard · Free trial · trial ends 2026-12-14 ·
  Renew, change plan or cancel"); identifiers under **Technical details**; an **Add an app** card with the same
  picker; link-by-identifier moved under **Advanced** (for on-premises installations).
- A school joins the customer's existing Munaxa organisation only when the operator ticks it and picks the
  organisation from the names this customer's own Docs or Work reported (the server enforces the same).
- A reported organisation without a name is named after the customer, never by its identifier.
- Every page says what it is for; the rail is grouped **Every day / Set up once / Records and help**; a **How
  Control works** page explains customer, app (tenant), plan, plan version, subscription, deployment and
  activation; statuses read Free trial, Payment overdue, Ended.
- A refused form keeps what was typed.

Screenshots after: `screenshots/01-dashboard.png`, `02-help.png`, `03-new-customer-filled.png`,
`06-after-add-work.png`, `07-error.png`.

## 3. Verification

- API 121/121 (new `customer-setup.e2e.spec.ts`, 7 cases: full setup with audit, all-or-nothing on refusal,
  join refused without Docs/Work, own-organisation and another-customer rules, add to an existing customer,
  duplicates / wrong product / permission, School deployment choice). Portal 58/58 (new `customer-setup.spec.ts`).
  Format, lint, typecheck, build green locally. **[V]**
- Browser (Playwright, local): new customer with Docs and a School joining Docs' organisation; Work added from the
  customer page; a refused form keeps its input. Database afterwards: Docs linked as `petra-logistics`, Work as
  the customer's name, onboarding `al-noor-school` → `petra-logistics`, existing organisation true. **[V]**

## 4. Independent review

Separate reviewer, code only. First pass: no Critical; **H1** operators with only `customers:write` could no
longer create a customer; **M1** in one call a school could join any organisation, not tied to the linked
tenant; **M2** a hidden join choice could still be sent; **L1** organisation hint was the display name; **L2**
required field inside a closed details; **L3** fieldsets without legend; **L4** vague error on a unique-key race;
note on idempotency keys after a success. All fixed in `568e439`. Second pass: all confirmed fixed; one new Medium (reported names joined without the deployment, and another customer's app linked by identifier not protected) and two Lows (case, names that are not organisation keys), fixed in `eb10f36`. Third pass: all confirmed fixed. Left open, Low: (a) a join can be refused when another customer's app has the same display name (fails safe, 409); (b) a customer whose organisation key appears nowhere on its Control records is protected only by Identity, so Identity should check on accepting an approval that the deployment's tenant belongs to that organisation **[R]** (ADR-0011 follow-up for the Identity thread).

## 5. State and next steps

- control#25 merged `8f3e50c` after CI green on `eb10f36`. **[V]**
- **[O]** Testing: a new Control image (published automatically from main) and Tamer's yes to roll it out. No
  migration, no new setting.
- **[R]** Munaxa Work should send its organisation's name to Control (`munaxa-tenant-label`, as Docs does), so
  Work organisations are listed by name.
