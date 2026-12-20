# Control website: how it could be simpler (proposal only)

**Date:** 20 Dec 2026 · **Asked by:** Tamer ("Could you check control if it can be more simplified using? Propose dont change anything")
**Scope:** munaxa-control portal at main `2f9003c` (after the 17 Dec redesign control#31 and the 20 Dec fixes control#33/#34). Read from the code; "now" pictures are the screenshots taken when control#31 was built. Testing is stopped, so no live run.
**Changed:** nothing. No code, no PR other than this report, no AWS.

## What is already simple [V]

These are one click plus one confirm today, so nothing to change:

| Task | Today |
| --- | --- |
| New customer (cloud or own server, plans, admin invite) | 5-step wizard, one page, everything made at once |
| Trial ending → Make it paid | Home "Needs you", 1 click |
| Renew 1 year (cloud and own server) | Home or customer page, 1 click |
| Late monthly payment → Payment received / Pause | Home, 1 click |
| Paused → Resume | Home or customer page, 1 click |
| Own-server setup file | Customer page, 1 click |
| Licence credentials for app servers | Delivered to AWS by Control itself (control#20) |

## Where it is still hard [V]

| # | Problem (from the code) | Where |
| --- | --- | --- |
| 1 | **Two pages for the same thing.** "Change plan" on an app card opens the old *subscription* page: "Tenant 9f3c…", "SaaS on work-nonprod", "v2", Entitlements, a Lifecycle grid with Mark past due / Enter grace / Expire now / Suspend / Cancel each with a Reason box, and a "plan version" picker. Ending an app for good (Cancel), issuing or revoking a licence, and the revocation list exist only there. All subscriptions and Reports also link there, not to the customer. | `subscriptions/[id]/page.tsx` |
| 2 | **Nine menu items, three of them the same list.** All subscriptions, Reports (overdue + ending in 60 days) and Own-server licences are filtered lists of subscriptions; Home "Needs you" already shows late, trial ending, term ending and paused. Activation code is a tenth page reached from Own-server licences. | `layout.tsx`, `subscriptions/`, `reports/`, `own-server/`, `activations/` |
| 3 | **Add an app works differently from New customer.** For Docs/Work it asks "Which organisation is theirs?" and offers only organisations the app has already reported (sightings), so it cannot make a new cloud app; no cloud / own-server choice, no "how they pay". The API already accepts the New customer way for adding apps (`POST /admin/customers/:id/apps` takes `NEW_CLOUD`), so this is portal work only. | `components/app-picker.tsx` |
| 4 | **Customers list says little.** Columns Name, Country, Contact, "Tenants" (a number), Status. You cannot see which apps a customer has or whether anything is late without opening each one; no filter except search. | `customers/page.tsx` |
| 5 | **Customer page hides actions in folds.** "More: link an app by its identifier, close the customer" opens to another fold "Advanced: …"; "Register a new server" is inside "Technical details"; Add an app form sits under History at the bottom. | `customers/[id]/page.tsx` |
| 6 | **Changing a price takes 5 steps with versions.** Open plan → Draft a new version (all fields again) → Create draft → Publish → Retire the old one. A new plan is created as a draft and must be published on a second page. List shows Code and "v1 published / v3 draft". | `plans/page.tsx`, `plans/[id]/page.tsx` |
| 7 | **Two word lists.** App cards say Paid / Free trial / Payment late / Paused; the subscription page, All subscriptions and its filter say ACTIVE, PAST_DUE, GRACE_PERIOD, SUSPENDED, EXPIRED. App servers page says deployment, tenant(s), credential, Issue credential. Help still teaches "plan version" and "tenant". | several |
| 8 | **Support:** Control has no support screens (no tickets, no "sign in as"). Nothing to simplify; adding one would be a new feature, so it is not proposed. | — |

## Proposal, most useful first [R]

| Pri | Change | Mockups | Size |
| --- | --- | --- | --- |
| 1 | **One place per customer app.** "Change plan" becomes a pop-up on the customer page with plans as cards by name (no versions, contract end unchanged). Rare actions go into a ⋯ menu on each app card: Change how they pay (API exists, `PUT /subscriptions/:id/payment-schedule`, no screen today), Their server moved, Paste an activation code, Licence history, End this app. The old subscription page leaves everyday use (kept only as History detail, or removed). Mark past due / Enter grace / Expire now are not offered to people (Control's own timers already do them). | `1-before.png`, `1-after.png`, `1b-after.png` | Portal only |
| 2 | **Add an app = the same steps as New customer** (Apps with cloud/own server → Plans → Check). Cloud apps are made automatically in the customer's existing Munaxa organisation; no picking from reported organisations. | `3-before.png`, `3-after.png` | Portal only (API ready) |
| 3 | **Menu from 9 to 6 items:** Home, Customers, Plans and prices, History, Settings (was App servers), Help. All subscriptions, Reports and Own-server licences become filter chips on Customers. | `6-rail.png`, `2-before.png`, `2-after.png` | Portal + one list filter in the API |
| 4 | **Customers list shows each app and its state** (symbol + Paid / Free trial / Payment late / Paused / own server) and the next date, with chips: Payment late, Free trial, Ending in 60 days, Paused, Own server, Closed. Replaces the "Tenants" number. | `2-after.png` | Same as 3 |
| 5 | **Customer page tidy:** one "⋯ More" button at the top (Edit details, All history, Link an app by its identifier for support cases, Close customer); no folded boxes at the bottom. | `4-after.png` | Portal only |
| 6 | **Plans in one pop-up:** plans as cards with price and how many customers; Edit opens one form, "Save and sell" makes and publishes the new terms behind the scenes, customers who bought keep theirs; "Stop selling" replaces Retire. New plan is on sale when saved. | `5-before.png`, `5-after.png` | Portal; API publish already exists |
| 7 | **One word list everywhere:** Paid, Free trial, Payment late, Paused, Ended, Closed; no Tenant, SaaS, deployment, credential, version, entitlements on any screen; Help updated to match. | — | Small |

None of these adds something Control cannot already do; each reorganises existing actions. Item 1 "Change how they pay" puts a screen on an API that has none today. Per the owner rule, nothing is built until Tamer picks.

## Mockups

All in `mockups/` (source `mockups.html`, the same navy look and Munaxa symbols as the 17 Dec redesign; "Munaxa" never translated). Red label = now, green = proposed.
![1-before](mockups/1-before.png)

![1-after](mockups/1-after.png)

![1b-after](mockups/1b-after.png)

![2-before](mockups/2-before.png)

![2-after](mockups/2-after.png)

![3-before](mockups/3-before.png)

![3-after](mockups/3-after.png)

![4-after](mockups/4-after.png)

![5-before](mockups/5-before.png)

![5-after](mockups/5-after.png)

![6-rail](mockups/6-rail.png)

