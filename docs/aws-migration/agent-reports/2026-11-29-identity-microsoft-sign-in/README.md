# Microsoft and Google sign-in on Testing (29 Nov 2026)

**State: SECRETS STORED (owner, 29 Nov), Testing switch PR open, nothing applied.** Company sign-in (munaxa-identity#32, runbook
`munaxa-identity docs/runbooks/sso.md`) is in the Identity image Testing runs (101ef90). It stays off
until `identity_sso_config` is set. This folder holds the custody step that puts the Microsoft and Google client
secrets into `munaxa-nonprod/identity` without it passing through Claude, plus the owner steps.

## Owner decisions (29 Nov, UTC)

| Time  | Decision |
| ----- | -------- |
| 09:46 | Asked whether Microsoft and Google sign-in exist; answered: built, not switched on |
| 09:47 | "Yes": send the registration steps |
| 10:01 | No card for Google Cloud billing is needed; Microsoft first needs an Azure account |
| 10:08 | Owner added a card to a free Azure account: "continue with azure" |
| 10:22 | "Now setup google if we finish azure": Google registration too; both secrets go in one custody run |
| 11:34 | Owner ran the custody script: new version `3a9814de-69be-4d37-a3a8-e6de90c2bc08` AWSCURRENT, both SSO keys added |

Microsoft client id `2754d556-7349-42b7-8f91-73ba417f1993` (public, from the owner 10:15).
Google client id `601355653687-v1bo4m6n03lcn51gc9lujrnivo7tn89g.apps.googleusercontent.com` (public, from the owner).

After the custody run (connector metadata only, no value read) [V]: `3a9814de-…` AWSCURRENT created 11:34:24Z,
`80914756-…` AWSPREVIOUS.

## What is in the repository

| File | What |
| ---- | ---- |
| `scripts/aws/owner/identity-sso-secrets.sh` | Owner CloudShell custody script. `add-key` with one or both of `IDENTITY_SSO_MICROSOFT_CLIENT_SECRET` and `IDENTITY_SSO_GOOGLE_CLIENT_SECRET` (one version for both), `replace-key` for rotation, `status`. One new `munaxa-nonprod/identity` version, every other key carried over byte for byte and checked before and after, the secret typed into hidden input only. Refuses the Entra **Secret ID** (a GUID) in place of the **Value**, a value that reuses another Identity secret, an unexpected bundle, an AWSCURRENT other than the version Testing pins (`EXPECTED_BASE`, review L-1), any caller other than root or MunaxaEngineering. |
| `scripts/aws/owner/test/test_identity_sso_secrets.py` | 23 offline tests through the fake AWS CLI; also added to `test_caller_identity.py` and the AWS Terraform workflow. |

Read-only AWS check (connector, 29 Nov ~10:20 UTC) [V]: `munaxa-nonprod/identity` has two versions,
`80914756-68cd-420d-8094-0fd49afe3492` AWSCURRENT (the stage C version Testing pins) and
`ad02f18e-…` AWSPREVIOUS; KMS key `45eda044-…`; no rotation. No value was read.

## Steps

1. **[O] Entra app registration** (done or in progress by the owner): multitenant, Web redirect URI
   `https://id.test.munaxa.com/api/auth/sso/callback`, client secret with 12-month expiry. The owner
   sends the **Application (client) ID** in chat (public); the secret **Value** never goes to chat.
2. **[O] Custody step**, AWS CloudShell in eu-central-1, signed in as root:

   ```bash
   curl -fsSLo identity-sso-secrets.sh https://raw.githubusercontent.com/munaxa/munaxa-platform/main/scripts/aws/owner/identity-sso-secrets.sh
   echo "ead59ea4401b660e88f9ac8ba8eba5c19000568a650b009722c620ec4dd1c11f  identity-sso-secrets.sh" | sha256sum -c -
   /bin/bash -p ./identity-sso-secrets.sh add-key IDENTITY_SSO_MICROSOFT_CLIENT_SECRET IDENTITY_SSO_GOOGLE_CLIENT_SECRET
   ```

   Type `ADD`, paste the Microsoft Value into the first hidden prompt and the Google client secret into the second. Send Claude only the
   `version_id` and `changed_key` lines.
3. **Claude: Testing PR** (DONE as a PR, see the PR "company sign-in, Microsoft + Google"; `nonprod.tfvars`): `identity_sso_config = { microsoft_client_id = "2754d556-…",
   google_client_id = "<…apps.googleusercontent.com>" }` and `secret_version_ids.identity` = the new version. Expected plan: the
   Identity task definitions replaced (new environment variables and one more secret reference),
   nothing else. Independent review, then merge under the standing rule.
4. **[O] yes** for the plan and apply (`aws-nonprod`). Apply only while Testing is down (the
   29 Nov lesson: an apply while a session is up plans the services down).
5. **Claude: connect one organisation** in the next Testing session (runbook "Connecting one
   organisation"): the customer's Directory (tenant) ID and domains, `sso-connection-add`,
   `sso-account-create` or `-convert`, `sso-connection-enable`. Keep one password administrator with
   MFA per organisation as break-glass.
6. **[O] Test**: sign in at `https://id.test.munaxa.com` with "Sign in with Microsoft or Google" and
   a work Microsoft account of that organisation.

## Review

Independent security review (folder `2026-11-29-identity-sso-secret-script-review`), head `cd1553b`: no
Critical, High or Medium. L-1 (base not compared with the pin) fixed: `EXPECTED_BASE`; L-2 (`status`
wording) fixed; L-3 (CloudShell container token in `env` argv for milliseconds, inherited by every
owner script) accepted for now, to be fixed in all owner scripts together. Re-review of the two-key mode: no
Critical/High/Medium; L-4 (a Google secret pasted into the Microsoft prompt) fixed: refused.

## Notes

- Review L-5 (29 Nov, #223): `EXPECTED_BASE` moved to `3a9814de-…` together with the pin, so the next
  `replace-key` works; the step 2 checksum above is the script at that commit.

- The secret expires after 12 months: rotate with `replace-key` before then (runbook "Secret
  rotation"), after moving `EXPECTED_BASE` to the pinned version of that time.
- The running Identity tasks keep their pinned version until step 4, so step 2 changes nothing that
  runs.
- Publisher verification (a verified `munaxa.com` publisher in Entra) needs the Microsoft Partner
  Network and is optional for Testing: customers' administrators see "unverified" on the consent page.
