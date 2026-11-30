# Security review of munaxa-identity#48 (ADR-0010)

An independent reviewer read the change itself (code and SQL, and Platform 2.5.0's sign-in and
reset services) for organisation isolation, invitation and join consent, session and token
scoping, and role escalation across organisations. Read-only; it ran no tests.

## Findings and outcomes

| ID  | Severity   | Finding                                                                                                                                                    | Outcome                                                                                                                                                                                 |
| --- | ---------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| R-1 | Medium     | A sign-in naming no organisation locked out only addresses that have an account somewhere, so ten wrong tries told an attacker the address is a Munaxa user. | **Fixed.** These sign-ins answer lockout from one counter per address, identical for unknown addresses; the home's own lock answers as a wrong password after the same hash work. Test added. |
| R-2 | Medium     | Once a person's home was locked, every organisation they joined answered "locked" while others answered "wrong password", listing their organisations.     | **Fixed.** A membership's sign-in answers lockout from the named organisation's counter, exactly like an address with no account there. Test compares the two answer sequences.          |
| R-3 | Medium     | A new customer's owner invitation nobody had used yet could become the person's home, leaving them unable to use either link.                               | **Fixed.** An unused invitation of any kind is never a home; the "in use elsewhere" rule agrees in SQL and TypeScript. Test added.                                                       |
| R-4 | Low-Medium | With Docs just-in-time accounts on, anyone who can invite into an organisation Docs also serves can give people Docs access.                               | **Accepted for now.** Keep Docs just-in-time off unless the customer wants every member in Docs. Follow-up: Docs checks a Docs role before creating an account.                         |
| R-5 | Low        | Opening an app's sign-in link moved the session to another organisation with no click.                                                                    | **Fixed.** The switcher page is shown and the person clicks (an origin-checked POST).                                                                                                    |
| R-6 | Low        | Converting a home to company sign-in would let that company's directory sign the person in everywhere.                                                   | **Fixed.** `sso-account-convert` refuses a home other organisations rely on.                                                                                                             |
| R-7 | Low        | The home account is not required to have a checked address.                                                                                               | **Accepted.** No path creates a local account with a known password without the inbox; requiring it would block existing operator accounts.                                           |
| R-8 | Low        | The per-person database functions accept any account id; a separate SQL-injection bug could list someone's organisations.                                | **Accepted and recorded.** Every caller passes values from authenticated state; the runtime role still cannot read the person table or merge accounts.                                  |
| R-9 | Info       | A switch whose old-session revoke failed left two live sessions.                                                                                           | **Fixed.** The switch now fails if the old session cannot be ended.                                                                                                                      |

## Checked and holding

- A membership can never hold a password, factor or company sign-in (database constraint), can name
  only the person with its own address, and a home cannot be linked to itself (trigger).
- The person table has forced row-level security and no privilege for the application role; the
  merge commands run only as the operator role.
- Joining needs the invitation link (256-bit token, re-checked under locks), a POST that is
  origin-checked and rate-limited, and changes nothing about the home.
- Token version of a membership is its own plus its home's, so any home credential change ends
  every membership's sessions; password change and factor changes also revoke them explicitly.
- Two-step: verification, enrolment, recovery codes and step-up act on the home's factor; each
  organisation's own policy is applied when signing in or switching there; a switch never
  satisfies a factor it did not prove and never lengthens a session.
- New pages escape every value; every `returnTo` is checked; the new routes are covered by the
  existing CSRF origin check and edge limits.
