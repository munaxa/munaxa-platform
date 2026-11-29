# SES production access request (draft, not sent)

Sent only after the owner's yes, with `sesv2:PutAccountDetails` in eu-central-1 through the AWS
connector. AWS reviews it by hand (usually within 24 hours) and replies to the account's contact
address.

| Field | Value |
| --- | --- |
| `MailType` | `TRANSACTIONAL` |
| `WebsiteURL` | `https://munaxa.com` |
| `ContactLanguage` | `EN` |
| `ProductionAccessEnabled` | `true` |
| `AdditionalContactEmailAddresses` | none (AWS uses the account's contact address) |

`UseCaseDescription`:

> Munaxa is a business software suite (documents, workforce and school management). Munaxa
> Identity, our sign-in service, sends only security email to its own registered users: a
> password-reset link when a user asks for one on our sign-in page, and a notice after their
> password changes. We send no marketing or bulk email and never send to purchased or third-party
> lists. Volume is low (tens to a few hundred messages a day at most). Messages are sent from
> no-reply@test.munaxa.com (testing) and later from our production domain, each a verified domain
> identity with DKIM. Requests are rate limited per address and per account. Every message uses a
> configuration set with the account-level suppression list for bounces and complaints, so we never
> send again to an address that bounced or complained, and TLS is required for delivery.
