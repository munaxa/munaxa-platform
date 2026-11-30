# One Munaxa account, many organisations (30 Nov 2026)

**Result:** one email address, one password and one two-step setup now work across every Munaxa
organisation a person belongs to, with a separate role in each, the way Microsoft, Google and Slack
work (owner decision, 30 Nov 2026). Repository work only: nothing is deployed and AWS was not
touched.

| Repository      | PR                                                              | Merged     | What                                                                                     |
| --------------- | --------------------------------------------------------------- | ---------- | ---------------------------------------------------------------------------------------- |
| munaxa-identity | [#48](https://github.com/munaxa/munaxa-identity/pull/48)       | `b770a4e`  | ADR-0010: accounts, sign-in picker, switcher, join page, credential rules, migration     |
| munaxa-control  | [#22](https://github.com/munaxa/munaxa-control/pull/22)        | `860bba4`  | Schools added on the customer's page like Docs and Work; "Switch organisation" in the menu |
| munaxa-work     | [#79](https://github.com/munaxa/munaxa-work/pull/79)           | `346ca8b`  | "Switch organisation" link in the admin workspace and both portals                       |

munaxa-docs and munaxa-school need no change: their sign-in already names the organisation, and
School's invitation call accepts Identity's answers as they are now.

## How it works

- **Home and memberships.** A person's password and second factor stay in the account they have
  today (their home). Each other organisation they join holds a membership with its own id, roles
  and status, and no password of its own.
- **Joining.** An administrator invites an address as before. If the address already has a Munaxa
  account, the email and the link say "join with your existing account" and offer a **Join**
  button. This also fixes Testing finding **B-4** (the link used to say it was invalid).
- **Signing in.** The organisation field on the sign-in page is optional. With one organisation the
  person goes straight in; with several they pick one. Apps that already know the organisation
  (Docs, School, the school code) never ask.
- **Switching.** Control and Work have a "Switch organisation" link. Opening an app for another of
  your organisations shows the same list; one click moves you.
- **Safety.** Password, reset and two-step changes apply to the person and end their sessions in
  every organisation. A membership disabled by one organisation stops there only. Roles never
  cross organisations.
- **Removed:** the startup refusal when a school shared its organisation with another app
  (identity#39), and the refusal to invite an address already used elsewhere.

## Existing accounts

Nothing to migrate: every existing account becomes a home with no memberships. People who already
have separate accounts in several organisations keep them until an operator merges them with the
person's agreement (`operator-cli person-duplicates`, then `person-merge`, operator database role
only). Steps are in munaxa-identity `docs/runbooks/organisation-roles.md`.

## Independent security review

No critical or high findings. Six fixed before merge, three accepted with reasons:
[01-SECURITY-REVIEW.md](01-SECURITY-REVIEW.md).

## Tests

Identity: 104 unit and **592 integration** tests pass against real Postgres and Redis (13 tests that
encoded the one-organisation rule were updated, 12 added). CI green on all three PRs before merge.

## What is left

1. **Testing:** needs a new Identity image from `b770a4e` (the migration
   `20261202090000_identity_person_memberships` runs with it) and new Control and Work images.
   Handed to the Testing thread; it needs the owner's yes before anything is applied.
2. **Acceptance on Testing:** in munaxa-test-school, invite admin.tamer@munaxa.com as staff; open
   the email and click **Join**; sign in at Docs, Work, School and Control with the same password,
   choosing the organisation when asked.
3. **School's organisation, open question.** At 12:33 UTC the owner chose to keep each school in its
   own Munaxa organisation (what happens today). Asked why School differs from Work, the honest
   answer is that the difference is small: School's shared server invites with its own key, while
   Work's invitations come from the customer's own administrator, but roles are per organisation
   and the one real gap (Docs creating accounts for every member, R-4) applies to Work too. The
   recommendation is now one organisation per customer for School as well (Control approval,
   Identity check, Docs role check, School change, review); the owner's answer is pending.
