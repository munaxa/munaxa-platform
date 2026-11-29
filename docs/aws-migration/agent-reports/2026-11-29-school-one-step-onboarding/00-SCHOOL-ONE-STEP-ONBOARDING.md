# A new school in one action (walkthrough H-1)

Date: 29 Nov 2026. Scope: repository only. Nothing deployed, no AWS, Testing or secret change.
Requested by the owner on 29 Nov 2026 at 20:47 UTC ("also fix all issues founded"), finding H-1 of
[2026-11-29-school-new-customer-walkthrough](../2026-11-29-school-new-customer-walkthrough/00-SCHOOL-NEW-CUSTOMER-WALKTHROUGH.md).

## Result

Onboarding a school drops from about six engineering steps and two restarts to **one action in
Munaxa Control**: "Schools" then "New school" (customer, school code and name, the principal's
name and email, an optional plan). Nothing restarts and no secret changes. Each school gets
**its own Identity organisation**, so one organisation per customer. `munaxa-group` and any key
starting `munaxa` can never become a customer's organisation; Control, School, Identity and both
databases refuse them.

| PR | Repository | What |
| --- | --- | --- |
| munaxa-identity#42 (merged `83dac38`) | Identity | Sign-in clients as data: a client with organisation `*` serves the organisations listed in a new table; `POST /api/auth/oidc/organisations` creates a customer organisation |
| munaxa-control#21 (merged `b4733e7`) | Control | "New school" request, the deployment's pull and report endpoints, the Schools portal page |
| munaxa-school#41 (merged `1e8f20e`) | School | `Tenant.identityOrganisation`, the deployment-wide sign-in client, the onboarding worker |

## How it works

1. **Control records the request.** An operator with customer and subscription rights asks for a
   new school. Control stores it as PENDING (`tenant_onboarding`) and can create the customer in
   the same transaction.
2. **The School deployment pulls it.** Every 30 seconds the deployment asks Control for its own
   pending requests, using the Control credential it already has
   (`GET /products/school/onboardings`, limited to its own deployment). Control never calls into a
   deployment and holds no new credential.
3. **School asks Identity for the organisation.** It calls `POST /api/auth/oidc/organisations` with
   its deployment client. Identity creates the organisation and records that this client serves
   it. An existing organisation is never handed over (`taken`), and 20 creations per client per
   hour is the limit.
4. **School makes the school.** It creates the school with that organisation, its roles and the
   principal (SchoolAdmin, no School password). This is the same code as `school:provision`.
5. **Identity invites the principal.** It emails a link to choose a Munaxa password, which also
   proves the address.
6. **School reports back and Control finishes.** Control links the tenant to the customer, starts
   the plan, and clears the principal's name and email from its record.

Sign-in after that uses one deployment client for every new school, sending
`organization=<school's organisation>`. Identity accepts only an organisation that client serves.
School checks the id token's organisation against the school's own, so a changed parameter fails.

Every step can be repeated safely. A retry finds the same organisation (`exists`) and the same
school, and Control ignores a second "done". A failed request keeps a code (for example
`SCHOOL_CODE_TAKEN`, `ORGANISATION_TAKEN`, `IDENTITY_REFUSED`) and the operator can press "Try
again". If Identity cannot be reached, the request is retried on the next pass.

## Guards

- An existing school or organisation is never taken over:
  - A school code with another organisation fails with `SCHOOL_CODE_TAKEN`.
  - An organisation used by another school fails with `ORGANISATION_IN_USE`.
  - A school code that already has its own configured client fails with `SCHOOL_CLIENT_CONFIGURED`.
- The shared-organisation guard of identity#39 still holds, in both directions:
  - A multi-organisation client cannot invite into an organisation that a configured client is
    bound to.
  - A single-organisation inviter is refused once a multi-organisation client serves its
    organisation.
- Identity's runtime role cannot write organisations or grants. Creation goes through one
  SECURITY DEFINER function with a pinned `search_path`, forced RLS and EXECUTE granted only to
  the runtime role.
- No personal data reaches logs or audit; audit entries carry codes and keys only. The operator's
  list never shows the principal's details.
- Everything is off by default:
  - Identity answers 404 unless `IDENTITY_OIDC_ORGANISATION_CLIENTS` is set.
  - School's worker runs only with `SCHOOL_ONBOARDING=enabled`, which requires Control-plane
    licensing, Identity sign-in and the deployment client.

## Independent security review

A separate reviewer read all three changes and found **no Critical or High**. Findings and outcomes:

| ID | Severity | Finding | Outcome |
| --- | --- | --- | --- |
| R-1 | Medium | A single-organisation inviter could still invite into an organisation that a multi-organisation client serves | Fixed (identity#42): `organisation_shared`; test added |
| R-2 | Low | Two simultaneous creations of the same key by one client: the loser got `taken` | Fixed: per-client advisory lock, and a lost race re-reads and answers `exists`; test added |
| R-3 | Low | The hourly creation limit was not serialised | Fixed by the same lock |
| R-4 | Low | A school code with its own configured client would sign in and invite in that client's organisation | Fixed (school#41): `SCHOOL_CLIENT_CONFIGURED`; test added |
| R-5 | Low | Retry needed fewer rights than the request | Fixed (control#21): retry needs customer and subscription rights; test added |
| R-6 | Low | The operator list returned the principal's name and email; failed rows keep them | List fixed (explicit fields; test added). A failed row keeps the details so "Try again" can invite; clearing them after a retention period is follow-up work |
| R-7 | Low | A school code of 1 or 2 characters with no organisation gave a 500 | Fixed: 422 with a clear message; test added |
| R-8 | Info | Key comparison was case-sensitive in the function | Fixed: compares in lower case |
| R-9 | Info | The function trusts the client id its caller passes | Accepted: only the service calls it, after authenticating the client |
| R-10 | Info | One organisation per school, so a customer with two schools has two organisations | By design for now: each school's staff, sign-in and invitations stay separate |

Remaining follow-up: R-6 retention (clear a failed request's personal details after a set time),
and a lease on pending requests if a School deployment ever runs more than one API replica. Today
a repeated pass is safe: the steps can be repeated and R-2 is fixed.

## Tests

- Identity: 14 new integration tests (organisations, including the shared-organisation one), and the RLS
  suite updated (the new function is the only SECURITY DEFINER). The affected files pass 64/64.
  Config unit tests 99. Typecheck and format are clean.
- Control: 6 end-to-end tests covering the whole flow, failure, retry, rights, the reserved
  organisation and tenant conflicts. API 113/113, portal 44/44, and the portal builds.
- School: 5 end-to-end worker tests against a real database (made, repeated, refused, Identity
  refused, Identity unreachable). Unit 543/543 and all end-to-end tests 351/351. The affected
  suites were re-run after main moved (#38).

## Turning it on in Testing (needs the owner's yes)

None of this is applied. When the owner says yes, and after the other thread's Testing change
(the demo school gets its own organisation, invitations on), the steps are:

1. **Identity:** add the deployment client `school-nonprod|*|<redirect>` with its secret, and list it
   in `IDENTITY_OIDC_ORGANISATION_CLIENTS` and `IDENTITY_OIDC_INVITE_CLIENTS`. Then run the new
   migration.
2. **School:** set `IDENTITY_SIGN_IN_DEPLOYMENT_CLIENT=school-nonprod` and its secret, and set
   `SCHOOL_ONBOARDING=enabled`. Then run the new migration.
3. **Control:** run the new migration.
4. New Testing images for all three, pinned the usual way. This is one Terraform change, and the
   other thread owns `nonprod.tfvars` tonight.
