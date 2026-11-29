# Addendum: review of the Resend key custody script

Date: 29 Nov 2026. Reviewed: `scripts/aws/owner/identity-resend-secret.sh` on munaxa-platform#217
at head `42f608a`, sha256 `5d28d1832ec73d83df56168010cdfaf5cb8db7ff7f8df062ddb62888fc45ff1c`, and
its 20 offline tests (`scripts/aws/owner/test/test_identity_resend_secret.py`, 20 passed locally).
The script copies `MAIL_RESEND_API_KEY` from `munaxa-nonprod/docs-api` version `43690bf5` into
`munaxa-nonprod/identity` as `IDENTITY_EMAIL_RESEND_API_KEY`, building on version `3a9814de`.
Read and review only: I did not run it against AWS. The review is posted on #217.

## Verdict

**No Critical, High or Medium findings.** The owner can run `copy-from-docs` in CloudShell.

| ID | Severity | Finding | Recommended action |
| --- | --- | --- | --- |
| K-L-1 | Low | Owner decision (11:49 UTC): Identity reuses the Docs Resend key. This supersedes R-L-1 (file 01). Docs and Identity now share sending reputation, rate limits and rotation (revoking the Docs key stops reset email), and the Identity task holds whatever scope the Docs key has. | Later, a dedicated sending-only, domain-restricted key through `replace-key` (already supported). |
| K-I-1 | Info | Secrets Manager has no conditional put. The label check before `PutSecretValue` is check-then-act, and the lock covers one CloudShell only. | Acceptable with one operator. |
| K-I-2 | Info | Pin interplay, described below. | Coordinate the `secret_version_ids.identity` line. |

## What was checked [V]

1. **Key exposure.** Every request goes through a `memfd` used as the AWS CLI's stdin
   (`--cli-input-json file:///dev/stdin`), so argv holds only fixed flags. CLI stdout and stderr are
   pipes, and only the error code is extracted on failure. Output lines carry names, version ids and
   fixed words only. `sys.excepthook` prints just the exception class. No core dumps
   (`ulimit -c 0`, `PR_SET_DUMPABLE 0`), `umask 077`, no `set -x`, and a quoted heredoc. The process
   runs under `env -i` and `python3 -I`, with AWS, proxy, CA and loader variables removed, pinned
   regional endpoints, and a root-owned AWS CLI v2. No file is written except an empty lock file and
   a temporary CLI home that is deleted afterwards.
2. **Version pins.** Docs is read only at `VersionId 43690bf5`, which equals
   `secret_version_ids.docs-api`, and is never written. The identity write requires AWSCURRENT
   `3a9814de` (the version #223 pins) and re-checks the labels just before the write. Afterwards it
   verifies the response, reads the value back and compares it byte for byte with the key set
   checked, and requires the labels to be exactly new=AWSCURRENT and `3a9814de`=AWSPREVIOUS.
3. **Guards.** Sourcing is refused. Exactly one of the four modes is accepted. The caller must be
   account 229251310592, as root or MunaxaEngineering through Identity Center. KMS key, rotation and
   replication are checked on both secrets. One run at a time (flock). COPY must be typed. The Docs
   value must be a Resend key, so the placeholder is refused. Refused: a key already present, an
   unknown extra key, repeated or reused values, or a failed merge self-check. Every other key is
   carried over unchanged. A lost write response is reported as `AFTER_WRITE_ATTEMPT`. Nothing is
   deleted.

## Pin interplay (K-I-2)

ECS and Terraform read `munaxa-nonprod/identity` only by the pinned version id, never by
AWSCURRENT. After the run, `3a9814de` stays as AWSPREVIOUS, so #223 (SSO) and the School thread's
combined apply keep working unchanged.

- The PR that sets `identity_email_config` must move `secret_version_ids.identity` to the new
  version. Otherwise ECS refuses to start Identity, because the Resend key is missing from the
  pinned version.
- #223, School and Resend all touch the same tfvars line, so only one PR at a time should change
  it, and whichever merges later must rebase.
- A later run of `identity-sso-secrets.sh` needs its expected base updated to the new version.
