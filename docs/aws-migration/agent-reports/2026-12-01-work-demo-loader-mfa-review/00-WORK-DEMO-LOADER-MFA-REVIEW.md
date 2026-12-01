# Independent security review: Work demo loader two-step sign-in (munaxa-work#87)

- Date: 1 Dec 2026
- Reviewed: munaxa-work#87, head `567f210` (branch `claude/project-thread-szyo56`), tooling only
  (`tooling/testing-data/`: `second-factor.mjs`, `credentials.mjs`, `load-synthetic.mjs`,
  `work-client.mjs`, `configuration-error.mjs`, README, tests).
- Compared against: munaxa-identity main `b11aab6` (`apps/api/src/mfa/mfa.controller.ts`,
  `mfa-flow.service.ts`, `auth/auth.service.ts`, `docs/runbooks/mfa.md`) and munaxa-platform main
  (`infra/aws/stack/work-demo.tf`).
- Mode: read-only. Nothing pushed to the PR branch, nothing deployed, no AWS call made.

## Verdict

**No Critical, no High. 1 Medium, 4 Low, 1 Info.** The PR does not relax any MFA rule: Identity
still decides when a factor is needed and Work still checks `mfa`. The author thread may merge.
M-1 is a cheap guard worth adding before the first Testing run.

**[V]** `node --test tooling/testing-data/*.test.mjs` at `567f210`: 57 tests, 57 pass.

## Design choice: key in memory only

**[R] Endorsed.** Identity generates the TOTP key at `POST /api/auth/mfa/enrollment` and returns it
once (`mfa.controller.ts` startEnrollment; "there is no route that returns a stored secret"). There
is no route to plant a known key, so an "AWS-generated key in the one-run secret" design would need
the loader to write the Identity-issued key back into Secrets Manager (task role
`secretsmanager:PutSecretValue`), leaving a long-lived second factor next to the password in the
same secret. Keeping it in process memory means no stored factor exists to leak; the cost is that
the account is unusable for sensitive Work permissions after the run until an operator reset,
which fails closed. Dropping the recovery codes unread is consistent with that.

## What was checked and holds

- **Identity routes match.** Login answers 401 with `AUTH_MFA_REQUIRED` / `AUTH_MFA_ENROLLMENT_REQUIRED`
  and a `__Host-mx_mfa` challenge cookie; `verify`, `enrollment`, `enrollment/confirm` read only that
  cookie; an `enroll` challenge reaches only the two enrollment routes. The loader sends the
  `origin` header the edge allow-list needs. **[V]**
- **Replay.** Identity claims the confirmed TOTP step (`mfa-flow.service.ts` after
  `confirmTotpEnrollment`). The loader's `freshCode` waits for the next 30 s step before any later
  verify, so renewals do not trip replay or the failure counter. **[V]**
- **No guessing loop.** A refused verify or confirm throws at once; nothing retries a code, so
  Identity's per-challenge and per-account failure limits are never approached by the loader. **[V]**
- **Secret handling.** Password, `LOADER_TOTP_SECRET`, the file key and the enrolment key are all
  registered for redaction before use; the enrolment `uri` (which contains the key) is parsed, never
  printed; error messages carry status codes only; recovery-code body never read; nothing written to
  disk; nothing on argv (so not in process lists). `LOADER_TOTP_SECRET_FILE` must be owner-only, with
  no override. **[V]**
- **Production.** `guardTargets` checks Work, Work API and Identity hosts; any `munaxa.com` host
  outside `.test.munaxa.com` is refused unconditionally, before any credential is read. The Origin
  header value is not a target. **[V]**
- **401 renewal.** Capped (`RENEWALS = 3` per client), never with a token file, and only re-sends a
  request Work refused before processing. Bounded even if the 401 is not an expiry. **[V]**
- **Testing design.** `work-demo.tf` creates a dedicated synthetic account (`example.test`, RFC 2606)
  with `work-testing-org-admin` and a generated password in the one-run secret, so in the planned run
  the factor belongs to nobody but the loader. **[V]**

## Findings

### M-1 (Medium) `--mfa-enroll` has no guard against a human account

Enrolment through a challenge revokes **every** session of the account and in all its other
organisations (`revokeAllForUser`, `revokeOtherMemberships`), and an enrolled account is asked for a
code at every sign-in (`auth.service.ts`: `verify` challenge for any enrolled account). If
`LOADER_IDENTIFIER` is ever a real person's account that has no factor yet (for example the owner's
one-account-many-organisations address), `--mfa-enroll` silently logs that person out of Control,
Docs, Work and School and leaves them with a factor nobody holds until `operator-cli mfa-reset`.
Needs a misconfiguration and is recoverable, Testing only, hence Medium.
**Fix [R]:** refuse `--mfa-enroll` unless the identifier is under `.test` (the Testing design uses
`example.test`), or require `--mfa-enroll=<exact identifier>` as confirmation.

### L-1 (Low) Renewal cap is per pass, not per run

`createWorkClient` is built once per `loadOnce`, so with `--dry-run-first` a run can sign in again up
to 6 times, while README and commit say "at most three times a run". Bounded; move the counter into
`session` or fix the wording.

### L-2 (Low) A factor can be created without a session

`confirmEnrollment` returns 200 without a session when the challenge was already spent or
`completeSignIn` is refused (for example `session-too-large`). The factor then stands, the loader
fails with "Identity sign-in answered 200" before writing any data, and the next run needs a reset.
Fails closed; the message should say the factor was set up and a reset is needed.

### L-3 (Low) The reset step is not wired in Testing

README says a later run needs `operator-cli mfa-reset`, but munaxa-platform has no Testing task for
it (only `bootstrap-account` tasks in `ops.tf` / `work-demo.tf`). Before a second demo run, add a
run-only reset task or a runbook step (an Identity task command override), or plan a fresh
synthetic account per run.

### L-4 (Low) `LOADER_TOTP_SECRET` as a plain variable

Accepted alongside the file. In ECS it must come through `secrets` (Secrets Manager), never task
`environment`, where it would be readable in the task definition. README should say so. Not used by
the planned enrol-only Testing run.

### I-1 (Info) Dry run under `--dry-run-first`

The dry run and the real load share one sign-in and one in-memory key, and the real load starts only
if the dry run returned; correct for an enrol-only run.

## Next steps

- Author thread: optionally fix M-1 (one guard) and L-1 wording, then merge.
- Testing run: unchanged plan (one-run secret, synthetic account), command override
  `--dataset demo --mfa-enroll --dry-run-first`; needs the owner's yes as before.
