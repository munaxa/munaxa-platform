# Independent security review: Identity company sign-in secret custody script (29 Nov 2026)

**Verdict: no Critical, High or Medium findings. Safe to merge and for the owner to run.**

- Subject: munaxa-platform#220, head `cd1553b`. The script under review is `scripts/aws/owner/identity-sso-secrets.sh`, sha256 `9c36ba8d43c8258552749f20762d62d7cb26f0f7dba14f7bf43021dceed79dea`. The PR also includes `scripts/aws/owner/test/test_identity_sso_secrets.py`, plus workflow and caller-identity test wiring.
- The review was posted on the PR as a COMMENT review with three inline Lows.
- Scope: read and review only. No AWS call was made.

## Findings

| Id | Severity | Finding | Recommendation |
| -- | -------- | ------- | -------------- |
| L-1 | Low | The new version is built on AWSCURRENT, which is never compared with the Testing pin `secret_version_ids.identity` = `80914756-68cd-420d-8094-0fd49afe3492`. If an unpinned version were written first, its values would be carried forward silently. There is no impact today: the implementer's read-only check shows AWSCURRENT == `80914756…`. | Refuse in the writing modes when `current` differs from an `EXPECTED_BASE` constant, or have the owner check the `bundle … current` line before typing ADD. |
| L-2 | Low | The header comment says `status` is "metadata only", but it calls GetSecretValue. Values stay in the process and only key names are printed. | Reword the comment so that CloudTrail expectations match. |
| L-3 | Low (inherited) | The CloudShell container credential token is passed as argv to `/usr/bin/env -i`, which leaves it briefly in `/proc/<pid>/cmdline`. CloudShell is single-user and the credential is short-lived; this is not the SSO secret. | Fix across all owner custody scripts together if they are ever revised. |

Informational: the PR was `dirty` at review time. The only conflict is the index lines in `docs/aws-migration/agent-reports/README.md`.

## What was checked

1. **The secret's path.** The value enters only through `getpass` on `/dev/tty`. It then becomes a JSON request in a memfd that is the AWS CLI's stdin (`--cli-input-json file:///dev/stdin`). It never appears in argv, the environment, a file, stdout or stderr. CLI stderr is captured and reduced to an AWS error code. `sys.excepthook` prints only the exception class name. `ulimit -c 0` and `PR_SET_DUMPABLE 0` are set. Shell history holds only the mode and key name. The CLI HOME is a private tempdir that is removed on every exit path.
2. **No echoed fallback.** Python's stdin is the heredoc, so without a TTY `getpass` raises EOFError and the script stops with `NO_TERMINAL`. It cannot fall back to echoed input.
3. **Other keys preserved.** Before the write, `bundle_problem` requires the six base keys, allows only the two SSO keys as extras, and checks that every value is a non-empty string, the URL schemes, and that values are distinct. During the merge, a self-check compares every other key with its value before the merge. After the write, the new version is read back byte for byte and the label sets must be exact. No value is printed. The key names match `infra/aws/stack/data.tf` `local.identity_secret_keys` and the stage C key list.
4. **Confirmation and input rules.** `ADD`/`REPLACE` must be typed exactly, before any GetSecretValue (tested). The script refuses an add when the key is already present, a replace when the key is missing or the value is unchanged, the Entra Secret ID (GUID), values in the wrong format, and values equal to or contained in another secret in the bundle.
5. **Guard rails.**
   - Caller: fixed account 229251310592; the caller must be root or `AWSReservedSSO_MunaxaEngineering_<16 hex>`, and the session name is never printed.
   - Region: endpoints pinned to eu-central-1.
   - Secret: name and ARN prefix, KMS key ARN (the same key as the other owner scripts and `aws_kms_key.data.arn`), not scheduled for deletion, no rotation, no replication, no AWSPENDING.
   - Process: refuses to run when sourced, takes a lock file with `O_NOFOLLOW`, runs under `env -i` with an allowlisted CLI environment (tested), and checks that the CLI is root-owned AWS CLI v2.
6. **Failure handling.**
   - A fresh `ClientRequestToken` per write keeps the CLI's own retries idempotent.
   - A lost write response is reported as `AFTER_WRITE_ATTEMPT` (tested).
   - A re-run after a write that did land stops at `KEY_ALREADY_PRESENT`, so it cannot double-write.
   - An interrupt before the write reports `NOTHING WRITTEN`.
7. **No effect on running services.** Nothing in `infra/aws/stack`, the connector task guard or the workflows gates on the identity bundle's AWSCURRENT. The tasks read the pinned version until a later Testing PR changes `secret_version_ids.identity` together with `identity_sso_config`.

## Tests run (review container)

- `test_identity_sso_secrets.py` and `test_caller_identity.py`: 22 passed, with 36 subtests.
- The docs, control, work and school custody suites all still pass.
- shellcheck was not available locally; CI runs it.

## Addendum: re-review at head `aa838a8` (29 Nov 2026, about 10:30 UTC)

This re-review covers the changes since `cd1553b`: commit 8573ff9 (the L-1/L-2 fixes), merge 7b843f3, and commit aa838a8 (Microsoft and Google added in one run). At this head the script's sha256 is `ba07b681a9825a5bb35f1ce2974fbaf9cb04e9fa6f10ef16b96b483a77d58cba`, and the PR no longer conflicts with main.

**Verdict: still no Critical, High or Medium findings. Safe to merge and run.**

| Id | Status | Note |
| -- | ------ | ---- |
| L-1 | Fixed | `EXPECTED_BASE = 80914756…` is checked in both writing modes before the confirmation prompt and before any GetSecretValue; a mismatch stops with `BASE_NOT_PINNED_VERSION`. Side effect: a re-run after a lost write response also stops safely. The constant has to move together with the pin before the next write, and tests cover that. |
| L-2 | Fixed | The comment now describes the GetSecretValue that `status` makes and says it prints key names only. |
| L-3 | Unchanged | Inherited from the other owner scripts; informational. |
| L-4 | New, Low | A Google value (`GOCSPX-…`) also matches the Microsoft format regex. If only the Microsoft key is added and a Google secret is pasted into that prompt, the script accepts it. The only effect is a failed Microsoft sign-in: the secret stays in AWS custody and nothing leaks. Suggestion: refuse `GOCSPX-` for the Microsoft key. |

What the two-key `add-key` mode does:

- Key names: it accepts two different names from the allow-list only. Bash checks them and Python checks them again (`KEYS_ARGUMENT`). `replace-key` still takes one key.
- Values: each key gets its own hidden prompt. Each value is checked for format and against every other value, including the key entered just before it in the same run.
- Writing: there is a single PutSecretValue, made only after both values pass. A bad second value writes nothing (tested).
- Output: only key names and the version id.

Tests run locally at aa838a8:

- `test_identity_sso_secrets.py`: 23/23 pass.
- `test_caller_identity.py`: passes.
- The docs, control, work and school custody suites: all pass.

No AWS call was made.

## Addendum 2: the SSO Testing pin, munaxa-platform#223 at head `5fb515a` (29 Nov 2026, about 11:55 UTC)

**Verdict: no Critical, High or Medium findings. One Low (L-5).**

The PR pins three things:
- `identity_sso_config`, with the public Entra Application ID `2754d556-…` and the Google client id `601355653687-….apps.googleusercontent.com`;
- `secret_version_ids.identity = 3a9814de-69be-4d37-a3a8-e6de90c2bc08`, the stage C version plus both SSO keys, written by the owner with the script reviewed above;
- the E-1 manifest, task guard, tftest and expected-changes declaration that go with them.

### Declaration and plan

- **Who reads the identity bundle.** Only two resources read `munaxa-nonprod/identity` at the pinned version:
  - `module.identity[0]`, through its secret map and the valkey `REDIS_PASSWORD` (`services.tf:179`, `:211`);
  - `db_admin[0]`, through `DATABASE_URL` (`ops.tf:140`).

  Both were already declared, so the combined total stays at 9 replaced task definitions. Identity-bootstrap, identity-probe and work-demo-account read only `identity-migrate`. `identity_cache` is not set in nonprod.
- **Manifest and guard.** Every identity reference in `nonprod.stage-e-tasks.json` and `e1-task-guard.py` is now `3a9814de`, with no `80914756` left. The two new secret references and `IDENTITY_SSO=enabled` plus the two client ids match `services.tf` `identity_sso_environment` and `data.tf` `identity_secret_keys`. `test_task_guard.py` passes locally (65 tests). The tftest now reads the pins and client ids from the manifest instead of keeping a second copy. The mocked plan tests run in CI.

### No secret values

The PR adds only a version id (metadata) and the two client ids, which are public. Both ids pass the `variables.tf` validations and Identity's own `ssoIssues` checks.

### Redirect and issuer

- **Redirect.** Identity at ab390ae contains #32 (`67b059d`). It builds the callback as `<trusted origin>/api/auth/sso/callback`. For `https://id.test.munaxa.com` that is exactly the redirect URI registered with Microsoft and Google. Callbacks built from the other trusted origins are unknown to the providers, so they fail closed.
- **Issuers.** Issuers are fixed in code, not configuration. Microsoft uses `https://login.microsoftonline.com/<connection tenant>/v2.0`, checked per organisation connection, which is correct for a multitenant app. Google uses `accounts.google.com`.
- **Half-configured providers.** Identity refuses a provider that has a client id but no secret, or a secret but no client id.

### Low L-5

`identity-sso-secrets.sh` still has `EXPECTED_BASE = 80914756…`. After the pin, the next `replace-key` stops with `BASE_NOT_PINNED_VERSION` until the constant moves to `3a9814de…`. This fails closed, so it is safe. Move the constant with the pin, as the script's comment asks.

No AWS call was made.
