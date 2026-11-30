# Control plans: pick features and limits from a list

**Date** 30 Nov 2026 · **Requested by** Tamer (12:09 UTC: "In plan make feature select from with description, not me to type, and limits also")
**Scope** Repo only. Nothing deployed, AWS untouched. Testing deploy needs owner yes.
**PR** [munaxa/munaxa-control#23](https://github.com/munaxa/munaxa-control/pull/23), **squash-merged `3fe205f`** (owner card "Merge and update Testing", 12:33 UTC), CI green on head `3863c4c` (after merging main `860bba4`).

## Problem [V]

In Munaxa Control, **Plans > New plan** had no feature or limit fields, and **Draft a new version** took features as typed keys and limits as typed `key=number` lines. Tamer hit this while creating a Work plan in Testing to give the Work test company a subscription. A typo or a missing limit is silent: the shared licensing contract reads a limit a plan does not list as **zero**, so a Work plan without `employees` licenses nobody.

## What changed [V]

- **Features** are tick boxes, one per feature the product checks, each with a plain-language description. A line says what every plan of that product always includes.
- **Limits**: every limit of the product is a number with a default and an **Unlimited** box. Storage is entered in GB (Docs stores bytes, converted with 1024^3; School stores GB).
- **New plan** picks the product first, shows that product's list, and creates the plan and its first draft version in one step. If the version fails after the plan was made, the form says so instead of inviting a duplicate.
- **New version** starts from the latest version. A limit the latest version left out starts at 0 (what the product read). Keys the product no longer checks are named and not carried over.
- Version cards and the subscription's "what the product receives" show names ("Payroll", "100 GB"), not keys.
- The form refuses any feature that is not in the product's list. The API and database are unchanged.

## Where the list comes from [V]

`munaxa-control/apps/portal/src/lib/plan-catalogue.ts` mirrors each product's own catalogue:

| Product | Features | Limits (default) | Source |
|---|---|---|---|
| Docs | api.access, integration.webhooks, sso.federation, audit.stream, esignature | users (25), storage.bytes (100 GB) | `munaxa-docs/packages/domain/src/licensing.ts` |
| Work | payroll, compensation, recruitment, performance, learning, career, relations, assets | employees (50) | `munaxa-work/apps/api/src/licensing/catalogue.ts`, ADR-0079 |
| School | api, ai_assistant, sso, jofotara, advanced_reports, automation, branding, white_label, custom_integrations, dedicated_support, enterprise_security, enterprise_ai | students (300), campuses (1), staff (20), storage_gb (10) | `munaxa-school/packages/domain/src/subscription.ts` |

Work core modules (people, organisation, employment, onboarding, attendance, leave, documents, letters, approvals) are never gated, as in ADR-0079.

**School note [V]:** School declares the 12 features, but no School route gates on them today; its four limits are enforced. The form shows this as a warning.

A test pins these keys, so a change in a product's catalogue needs a matching change here.

## Review [V]

Independent review (separate agent, code only): keys and units match all three products; no type or lint problems. Findings and outcome:

| # | Severity | Finding | Outcome |
|---|---|---|---|
| 1 | Medium | Docs storage that is not a whole GB could not be carried over to a new version | Fixed: GB may be a fraction for byte-counted storage |
| 2 | Low-Med | Plan created but first version failed left a confusing retry | Fixed: clear message pointing to the plan |
| 3 | Low | A limit missing from the latest version was refilled with the default, not 0 | Fixed: starts at 0 |
| 4 | Low | React resets the ticks after a refused submit | Not changed (existing behaviour of every form in the portal) |

## Tests [V]

`plan-catalogue.spec.ts`, 11 tests: catalogue keys per product, form reading (GB to bytes, fractions, Unlimited, refusals), new-version start, display names. CI green on `187c7f6`. The old free-text parsers and their spec were removed.

## Owner actions [O]

1. Done: munaxa-control#23 merged `3fe205f`.
2. Testing: Control `3fe205f` goes into today's combined Testing roll (Identity/Control/Work) prepared by the "Bring Testing up for owner testing" thread; its apply needs your clicks there.
