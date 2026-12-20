# Terms published, and Control's reminder email (20 Dec 2026)

## Terms of use

- Owner, 17:57 UTC: "Consider the lawer done". munaxa/munaxa#278 merged as 94cef96.
- Website workflow "Deploy Cloudflare" for 94cef96 finished with success. https://munaxa.com/terms now shows the 90-day section.

## Why Control needs a Resend key

Control emails the customer 30 days and 7 days before deletion. A deletion is handed out only after the
7-day email went out, or after staff recorded that they told the customer. Without email, no data is
ever deleted. Identity and Docs already hold the Resend key. Control's own secret bundle
(`munaxa-nonprod/control-api`) holds only `DATABASE_URL`.

## What this PR adds

- `scripts/aws/owner/control-resend-secret.sh`: an owner-run CloudShell script, built like
  `identity-resend-secret.sh`. Mode `copy-from-docs` copies `MAIL_RESEND_API_KEY` from the pinned
  docs-api version (43690bf5) into `munaxa-nonprod/control-api` as `CONTROL_EMAIL_RESEND_API_KEY`. The value
  stays inside AWS and is never printed. Other modes: `status`, `add-key`, `replace-key`.
- `scripts/aws/owner/test/test_control_resend_secret.py`: 20 offline cases. CI runs it in aws-terraform.

## Switch-on order

1. Owner, in CloudShell: `/bin/bash -p ./control-resend-secret.sh copy-from-docs`, type `COPY`, and send
   the `version_id` line back.
2. After that: a tfvars PR sets `control_email_config = { from_address = "no-reply@mail.munaxa.com" }` in
   `nonprod.tfvars`. It must not be applied before step 1: ECS refuses to start control-api when the
   secret lacks the key.
3. Apply at the next Testing start, with owner Approve. Testing stays off until the owner says start.
