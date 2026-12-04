# AWS credits through Cloudvisor: does Munaxa qualify?

Date: 4 Dec 2026. Requested by Tamer ("Can I have benefited from Cloudvisor?" then "Yes check").
Scope: research only. Nothing was signed up for, nobody was contacted, and no AWS setting was changed.

## Short answer

Yes, Munaxa can very likely get free AWS credits, but the safe way is to apply to **AWS Activate Founders directly**, not to join Cloudvisor's billing ("Resell") program.

- **Activate Founders**: US$1,000 in credits to start, with "select startups" able to reach up to US$5,000 over time. Free. No investor needed.
- **Activate Portfolio** (up to US$100,000 on Cloudvisor's page, up to US$200,000 on AWS's page) needs an Org ID from an Activate Provider (an accelerator, VC or similar). Munaxa has no such investor today, so this tier is not open yet.
- **Cloudvisor's Resell program** (3% off AWS spend, cheaper CloudFront) requires the AWS account to **leave its own AWS Organization and join Cloudvisor's**. Munaxa's account `229251310592` is the *management account* of its own Organization (`o-6i2zz7t70i`) with the workload accounts and SCPs under it. A management account cannot join another organization without dismantling Munaxa's organization first. That would break the Testing setup and the cost/region guardrails. **Do not join it.**
- Cloudvisor's terms also say credits obtained through them are not transferred back if you leave.

## Eligibility check for Munaxa (AWS Activate Founders)

| Rule (AWS) | Munaxa | Status |
|---|---|---|
| Founded in the last 10 years | Young company | Likely OK (Tamer to confirm founding date) |
| Pre-Series B, self-funded for Founders | Self-funded, no investor | OK |
| New to Activate credits (or asking more than before) | No sign of earlier Activate credits | Likely OK, not verified in AWS (see below) |
| AWS account on a paid plan, active | `229251310592` is active and billed | OK |
| A fully working company website | munaxa.com | Must be live and look like a real product site |
| Business email on the company domain for the Activate profile | e.g. an @munaxa.com address | Needed |
| Country restrictions | None stated by AWS or Cloudvisor for Jordan | OK |

Credits usually expire in 1 to 2 years, start applying within hours of approval, and do not cover past bills. Some items are excluded (Mechanical Turk, AWS Managed Services, Professional Services, Training).

### How credits reach the Testing account

Munaxa runs Testing in a member account, not in `229251310592`. AWS's rule is that **credit sharing is on by default in an Organization**: credits on the management account apply to the whole organization's bill, including member accounts, unless sharing has been turned off on the Billing preferences page. So linking the management account (`229251310592`) as the startup's primary account is the right choice, and the credits will cover Testing.

## Does Cloudvisor's offer touch the Organization or SCPs?

| Cloudvisor option | What it needs | Effect on Munaxa |
|---|---|---|
| Free consultation to help apply for Activate | A 30-minute call and a form | No AWS change. Harmless, but optional: the Founders form is simple to do alone |
| Resell / billing discount (3%, CloudFront 50 to 90% off) | "you will need to leave the old Organization and join ours" | Not possible without tearing down Munaxa's Organization, SCPs and account structure. Not recommended |
| AWS Billing Transfer (an AWS feature some partners use) | Partner pays the bill, Munaxa keeps its own Organization | Cloudvisor's pages do not offer this. Munaxa would lose visibility of real AWS prices and its own Credits page. Not needed at Munaxa's spend |

The 3% discount is also paused while credits cover the bill, so it would save almost nothing in the Testing stage.

## Recommended steps for Tamer (about 20 minutes)

1. Make sure munaxa.com is live and shows the product.
2. Go to https://aws.amazon.com/startups/credits and press **Apply**.
3. Create or sign in with an **AWS Builder ID** (a personal email is fine for this).
4. Fill in the Activate profile with a **@munaxa.com business email**, company details, and "self-funded".
5. Choose **Founders**.
6. **Link the AWS account** `229251310592` (sign in as root when asked, which matches the current setup).
7. Submit. AWS says a decision comes in about 7 to 10 business days. Approved credits show under Billing, Credits.

Later, if Munaxa joins an accelerator or takes investment, ask that provider for an Activate Org ID and apply again for the Portfolio tier; AWS only adds the difference above what was already received.

## What was not verified

- Whether the account already has credits: the read-only AWS check could not run because the AWS connector's sign-in has expired. Tamer can see this himself under Billing, Credits in the AWS console.
- Munaxa's exact founding date and whether munaxa.com counts as "fully functioning" for AWS reviewers.
- Credit sharing is assumed to be at the AWS default (on); not checked in the account.

## Sources

- AWS Activate credits: https://aws.amazon.com/startups/credits
- AWS Activate FAQ guide: https://aws.amazon.com/startups/learn/everything-you-need-to-know-about-aws-activate-credits
- AWS Activate step-by-step: https://aws.amazon.com/aws-startups/learn/applying-for-aws-activate-credits-a-step-by-step-guide/
- AWS credit sharing in Organizations: https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/useconsolidatedbilling-credits.html
- AWS Billing Transfer: https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/orgs_transfer_billing.html
- Cloudvisor free AWS credits: https://cloudvisor.co/free-aws-credits/
- Cloudvisor for startups: https://cloudvisor.co/for-startups
- Cloudvisor AWS Resell: https://cloudvisor.co/services/aws-resell/
