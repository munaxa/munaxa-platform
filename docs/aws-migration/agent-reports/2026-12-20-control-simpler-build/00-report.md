# Simpler Control website: all seven built (20 Dec 2026)

**Owner pick (20 Dec 12:59 UTC): "Build all seven"** from the
[proposal](../2026-12-20-control-simpler-proposal/00-proposal.md).

- PR: [munaxa/munaxa-control#35](https://github.com/munaxa/munaxa-control/pull/35), branch `claude/project-thread-cklg94`.
- **Not deployed.** Testing needs a new Control image and the owner's yes. No database migration.
- Security review: [2026-12-20-control-simpler-security-review](../2026-12-20-control-simpler-security-review/). It found 0 Critical, 0 High, 0 Medium and 2 Low. Both Lows were fixed in `a8dec7b`, and the re-check leaves 0 open.

## What changed

| # | Change | Where |
|---|---|---|
| 1 | Change plan is a pop-up with plan cards. Rare actions sit in a ⋯ menu on each app card: change how they pay, their server moved, paste an activation code, licence history, withdraw a licence, end this app. The old subscription page stays, linked only from Technical details, for marking a payment late or ending a term by hand. | Customer page |
| 2 | Add an app uses the same steps as New customer, without the Customer step. New cloud apps join the customer's own Munaxa organisation. | `/customers/:id/add`. API: NEW_CLOUD `existingOrganisation`, proven by Control's own DONE onboarding that made the organisation, or by the customer's reported Docs/Work label |
| 3 | The menu goes from 9 items to 6: Home, Customers, Plans and prices, and under More: History, Settings (app servers), Help. `/subscriptions`, `/reports` and `/own-server` now redirect to Customers chips. | Rail |
| 4 | The Customers list shows each app with its state and next date. Chips with counts: Payment late, Free trial, Ending in 60 days, Paused, Own server, Closed. | API `GET /admin/customers` returns `apps[]` and `counts`, and takes `?show=` |
| 5 | The customer page has one "⋯ More" menu (Edit details, All history, Link an app by its identifier, Close customer) and no folds. | Customer page |
| 6 | Plans: one card per plan, edited in one form with **Save and sell** and **Stop selling**. Versions are hidden; earlier sold terms are listed folded. | API `POST /admin/plans/:id/sell` and `/stop-selling` (catalogue:write, one transaction, audited) |
| 7 | One word list: Free trial, Paid, Payment late, Paused, Ended, Ended for good. History sentences and Settings use plain words (key, withdraw, app server). | Everywhere |

**Price fix:** JOD prices were divided by 100, but a dinar has 1,000 fils (ISO 4217). Prices now show and are typed in dinars. A price entered in Testing under the old rule will display differently.

**Kept as designed:** the admin's name and email from earlier onboardings stay hidden from operators and are wiped when the onboarding is done (an existing test enforces this). So Add an app asks for the admin again.

## Security review fixes (a8dec7b)

- **L-1:** a cloud setup that finishes after Save and sell or Stop selling now starts its subscription on the terms it was sold. A retired version is accepted only from Control's own approved request, never from a request body, and a draft never.
- **L-2:** a request for a new organisation is refused (409) when another customer's request, app or reported label names it. No failed row can hold the name.

## Checks

- API: typecheck, lint, 143/143 tests (7 new).
- Portal: typecheck, lint, 79/79 tests, `next build`, Prettier clean.
- Run locally with seeded customers. Save and sell, Stop selling, and Add an app (School joining `petra-logistics`) all work end to end.

## Screenshots

`screenshots/`: 02 Customers, 03 Payment late chip, 04 customer page, 05 More menu, 06 app card ⋯ menu, 07 Change plan, 08 Add an app, 09 Plans, 10 plan form, 11 Settings.
