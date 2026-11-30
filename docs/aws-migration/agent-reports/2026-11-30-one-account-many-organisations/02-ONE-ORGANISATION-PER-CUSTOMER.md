# One organisation per customer, School included (30 Nov 2026)

**Result:** when a customer that already uses Docs or Work adds School, the school now joins that
customer's existing Munaxa organisation, so its people keep one account and one membership. Owner
decision, 30 Nov 2026 12:37 UTC: "Yes, one organisation per customer". This is repository work only.
Nothing is deployed and AWS was not touched.

| Repository      | PR                                                         | Merged    | What                                                                                                                         |
| --------------- | ---------------------------------------------------------- | --------- | ---------------------------------------------------------------------------------------------------------------------------- |
| munaxa-identity | [#49](https://github.com/munaxa/munaxa-identity/pull/49)   | `b3ac060` | ADR-0011. Serves an existing organisation only with an approval Munaxa Control signed. Each approval grants once.            |
| munaxa-control  | [#24](https://github.com/munaxa/munaxa-control/pull/24)    | `e1c55f0` | A checkbox on the customer's page: "This customer already has this Munaxa organisation". Control signs the approval.         |
| munaxa-school   | [#42](https://github.com/munaxa/munaxa-school/pull/42)     | `1e1c754` | The new-school worker passes Control's approval to Identity.                                                                 |
| munaxa-docs     | [#194](https://github.com/munaxa/munaxa-docs/pull/194)     | `0e24ff2` | Docs decides who is in Docs: just-in-time accounts are off unless a Docs administrator turns them on. This closes R-4.       |

## How it works

1. On the customer's page in Control, the operator adds a School tenant and ticks **"This customer
   already has this Munaxa organisation"**. Control accepts this only when the customer already has
   a Docs or Work tenant, and only for an organisation that no other customer's request named.
2. When the School deployment collects the request, Control signs an approval with its licence key.
   The approval names one organisation and one product, and it lasts one day.
3. School passes the approval to Identity. Identity checks it with Control's public key
   (`IDENTITY_CONTROL_APPROVAL_KEY`). It then lets the School deployment serve that organisation.
   This is recorded in the audit with the approval's id.
4. Some things are unchanged:
   - Munaxa's own organisations are never handed over.
   - Each organisation is served by only one multi-organisation client.
   - Joining an organisation gives a person no roles. What someone may do in each product is still
     decided by that product's own roles.
5. Docs no longer creates an account for every member of the organisation. A Docs administrator
   adds people, and each person's first Munaxa sign-in links to that account.

## Security review

An independent review found no Critical issues. There was one High finding, two Medium and several
Low and Info findings. The fixes were made before merging.

| #   | Finding                                                                                                         | Outcome                                                                                                                                                                                                                                            |
| --- | --------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | High. Control signed an approval for any organisation key the operator typed, even one belonging to another customer. | **Reduced.** An approval is now given only for a customer that has Docs or Work, and never for an organisation another customer's request named. The residual risk is an operator typo on a customer that has Docs or Work. It is recorded in ADR-0011, along with how to take a grant back. |
| 2   | Medium. An approval could be replayed, and it was valid for 7 days.                                             | **Fixed.** Each approval grants once (its id is recorded), and approvals now last 1 day.                                                                                                                                                           |
| 3   | Low. Two clients granting the same organisation at once got a 500 error.                                        | **Fixed.** Grants are locked per organisation.                                                                                                                                                                                                     |
| 4   | Low. Grants skipped the limit of 20 per hour.                                                                   | **Fixed.**                                                                                                                                                                                                                                         |
| 5   | Low. The database alone no longer guaranteed that an existing organisation is never handed over.                | **Reduced and recorded.** A grant needs an unused approval id and is audited.                                                                                                                                                                      |
| 6   | Low. The audit did not name the approval behind a grant.                                                        | **Fixed.**                                                                                                                                                                                                                                         |
| 7   | Low. One signing failure stalled every pending request.                                                         | **Fixed.** A failure now holds back only its own request.                                                                                                                                                                                         |
| 8   | Info. The key type was not pinned to the algorithm.                                                             | **Fixed.** ES256 needs a P-256 key and RS256 a plain RSA key.                                                                                                                                                                                      |
| 9   | Info. The licence key now also authorises organisation grants.                                                  | **Accepted.** A dedicated key is a possible follow-up.                                                                                                                                                                                             |
| 10  | Info. Turning Docs just-in-time accounts off also affects company sign-in providers, and accounts already created stay. | **Accepted.** There are no real customers yet. Accounts Docs created this way in Testing should be checked before go-live.                                                                                                                         |
| 11  | Info. A stale comment in Identity's invitation code.                                                            | **Fixed.**                                                                                                                                                                                                                                         |

## Tests

- Identity: the full integration suite passed locally, 593 of 593. It covers every refusal, the
  grant, a retry, another client, Munaxa's own keys, and replaying an approval after its grant was
  removed.
- Control: the API suite passed locally, 114 of 114. Its tests verify the approval with the
  published public key alone and check the new refusals.
- School and Docs: new end-to-end and integration tests ran in CI.

## For Testing (needs the owner's yes)

- New images from main for Identity, Control, School and Docs. Each has a migration:
  - Identity: `20261203090000`
  - Control: `20261203100000`
  - Docs: `20261203110000`
- Set `IDENTITY_CONTROL_APPROVAL_KEY` to Control's public licence key. Control publishes it at
  `GET /api/v1/licensing/public-keys`, and it is not a secret. While it is empty, every approval is
  refused and School only creates new organisations, as before.
