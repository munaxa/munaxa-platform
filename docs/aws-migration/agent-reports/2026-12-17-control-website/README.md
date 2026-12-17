# Control website redesign, simpler licensing, payments and pause (17 Dec 2026)

**Status:** built and tested locally. The pull request is [munaxa-control#31](https://github.com/munaxa/munaxa-control/pull/31). Nothing is deployed, and Testing stays off until the owner says start.

## What the owner asked

The thread was "Improve the Control website" (17 Dec 2026). The owner asked for these things, in order:

1. Show one screen of Control.
2. Make licensing simpler for a new customer and for an on-premises customer.
3. He chose all three proposals:
   - Docs and Work invite the admin by email, as School does.
   - One-click Make paid and Renew.
   - Own-server apps in the same form, with one setup file.
4. Redesign the website in steps and show it first. 8 mockups were sent, then 10 after his changes:
   - Each app is shown by the Munaxa symbol in its own colour.
   - A subscription can be paused when a monthly payment is not paid.
5. Asked how pausing could be automatic without a pay portal. Answer: Control cannot know when someone pays, so pausing is manual.
6. "Yes please": build it as shown, with pausing manual only.

## What was built (munaxa-control#31)

### Website

| Screen | What it does |
| --- | --- |
| Menu | Navy, with the Munaxa symbol. Items: Home (with a count), Customers, Own-server licences; under Set up once: Plans and prices, App servers; under Records: All subscriptions, Reports, History, Help. |
| Home | Four numbers: customers, paying, on free trial, own-server licences. **Needs you** lists late monthly payments, paused apps, trials ending in 14 days, terms or licences ending in 30 days, and failed set-ups. Each line has its button: Payment received, Pause, Make it paid, Renew 1 year, Try again. **Apps in use** shows the count for each app. |
| New customer | Five steps: (1) the customer; (2) the apps and where each runs, Munaxa cloud or their own server; (3) plan cards, with free trial or paid from today, 1 month, 6 months or 1 year, and every month or all at once; (4) the admin, invited by email, the organisation key and, for School, the school name and code; (5) check and create. It sends one request, which makes everything or nothing. |
| Customer page | One card per app with its plan and price, paid-until, a red "Unpaid · N days late" label, and the contract or licence end date. Buttons: Setup file, Payment received, Renew 1 year, Change plan, Pause, and when paused, Payment received, resume and Resume. Also on the page: Being set up, History in plain words, Add an app, and "More" with link by identifier and Close customer. |
| Own-server licences | Every own-server app with its licence end, Setup file and Renew 1 year, which makes a new licence for the same server. |
| History | The audit trail in plain sentences, which can be filtered to one customer. |

Every button that changes something asks once, in a dialog, and is recorded in History.

### Server (Control API)

- **Payments, recorded by hand.** `POST /admin/subscriptions/:id/payments` takes 1 to 12 months and resumes a paused app by default. `PUT /admin/subscriptions/:id/payment-schedule` sets how the customer pays. Monthly subscriptions carry `paid_until`, and are late once that date has passed. **Pause** is the existing SUSPEND: read-only in the apps, nothing deleted, and only ever done by an operator.
- **`GET /admin/reports/needs-you`** feeds Home. The dashboard now also counts own-server apps and late payments.
- **Own server in the same form.** In one transaction it makes:
  - the tenant, with a UUIDv7 identifier;
  - the subscription;
  - the installation;
  - a licence bound to that installation.

  `GET /admin/subscriptions/:id/setup-file` returns one ZIP for the customer's IT team: `<app>.license`, `<app>.env` with public values only, and `README.txt`. The download is audited.
- **Contract length** can be set in months for a new subscription, and for Make it paid or Renew. A renewal starts from the end of the current term, so renewing early loses nothing.
- **Docs and Work made for the customer.** Control can ask a Docs or Work deployment to make the customer's organisation and invite the admin. A customer's cloud apps share one organisation; the second app waits for the first.
- **Subscription list.** It can now filter by where the app runs and carries the latest licence. It also fixes a bug where the product filter was dropped when a customer filter was given too.
- **Migration** `20261218090000_payments_and_cloud_onboarding` only adds: nullable columns, checks, one partial index and one foreign key.

## Not done, and why

1. **The Docs and Work servers do not yet make the customer's organisation.** Control's side is ready and tested, but the servers need new work in three places:
   - **Identity:** a `work-*` and a `docs-*` organisation client, and a way to give the invited admin their Work role.
   - **Work:** a worker that binds the new tenant. Today only the owner database role can write bindings, by design.
   - **Docs:** its own provider records.

   Until that ships, the New customer form offers the Munaxa cloud only for School (`CLOUD_SETUP_READY` in the portal). Docs and Work can still be set up on the customer's own server, or linked to an organisation they already have through Add an app.
2. **Extend trial** (in the mockup) has no API, so it was left out.
3. **The pause email to the customer** (in the mockup) was left out because Control has no email.
4. **Add an app** on the customer page still uses the older picker.

## Checks

- API tests: 136 of 136 pass, including 15 new ones covering payments, pause and resume, Needs you, own-server setup and ZIP contents, permissions, shared-organisation onboarding, contract length, and the runs-on filter. Typecheck and ESLint are clean.
- Portal tests: 73 pass, with new specs for Home lines, the five steps and History wording. Typecheck and ESLint are clean.
- Clicked through locally with demo data:
  - Home and all five New customer steps, then creating a customer with Docs on their own server and School in the cloud.
  - Downloading the setup ZIP, which held the licence, env and README.
  - Pause from Home, then Payment received, resume on the customer page.
  - The Own-server licences and History pages.
- Self-review of the risks:
  - The one-click `back` path accepts only a site path.
  - Setup-file and History identifiers are checked before use.
  - The New customer request is checked strictly again by the API.
  - The ZIP's env file cannot be broken by a customer name, because names refuse control characters such as new lines.
  - The setup file needs `control:licences:issue` and is never cached.

  An independent security review has not been done yet.

## Screens

| | |
| --- | --- |
| Home | ![Home](screens/01-home.png) |
| New customer, apps | ![Apps](screens/03-new-customer-2-apps.png) |
| New customer, plans | ![Plans](screens/04-new-customer-3-plans.png) |
| Customer created (own-server setup file) | ![Created](screens/07-customer-created.png) |
| Customer with a late payment | ![Late](screens/08-customer-payment-late.png) |
| Pause dialog | ![Pause](screens/09-pause-dialog.png) |
| Paused | ![Paused](screens/10-customer-paused.png) |
| Own-server licences | ![Own server](screens/12-own-server-licences.png) |

All the screens are in [screens/](screens/).

## Next

- The owner looks at the screens. Merge munaxa-control#31 once he is happy with it.
- Run an independent security review.
- Owner decision: whether to build the Docs and Work side of "made for the customer", which touches Identity, Docs and Work.
- Deployment to Testing needs a new Control image and one migration, and only when the owner says start.
