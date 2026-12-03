# Follow-up review: Docs digests from publish-run artifacts (munaxa-platform#341)

- Date: 3 Dec 2026, about 20:45 UTC. Read-only; no code changed in #341, nothing applied to AWS; Testing stays off.
- Reviewed: #341 head `6fff32c` (`scripts/aws/testing-cd/resolve_images.py`, its tests, builder report note) and
  munaxa-docs `.github/workflows/publish-images-testing.yml` on main (the artifact producer).
- Why the change: the first real CD run could not `ecr:DescribeImages` the `munaxa-docs/*` repositories. They carry
  Docs Production tags, and every deployer guardrail refuses them. #341 keeps that deny and changes no IAM.

## Result

**0 Critical, 0 High, 1 Medium, 2 Low.** Keeping the deny is the right call. The new trust source is acceptable once
M-1 is fixed.

## What holds

- **Only the real publish run counts.** `_publish_run_ok` requires a successful run, `head_branch == main`, the exact
  path `.github/workflows/publish-images-testing.yml`, event `workflow_run` or `workflow_dispatch`, and
  `head_repository` and `repository` both `munaxa/munaxa-docs`. A fork's CI can trigger a `workflow_run` with
  `head_branch = main`, but it has the fork as `head_repository` and is refused. Docs' own `source` job also refuses
  such runs.
- **The artifact belongs to that run.** It is listed under `/actions/runs/<id>/artifacts`, matched by exact name,
  not expired, `workflow_run.id` must equal the run, and exactly one must exist. Artifacts of other workflows or runs
  cannot be substituted.
- **The value is bounded.** The digest line must be `229251310592.dkr.ecr.eu-central-1.amazonaws.com/munaxa-docs/<that
  repository>@sha256:<64 hex>`. Docs ECR tags are immutable and only the Docs publisher roles push there, so a digest
  can only name an image Munaxa built. Withdrawn digests are still refused by the stack's `var.images` validation,
  and the plan guard still allows nothing but those pins.
- **Token handling.** `artifact_file` sends `GITHUB_TOKEN` only to `api.github.com`, with a redirect handler that
  refuses to follow. It takes the `Location`, requires `https://`, and fetches the storage URL with no
  `Authorization` header. The token never reaches the blob store.
- The producer job runs in `image-testing` on main, and the digest it records is the one it pushed and pulled back to
  verify. `pull-identity` then confirms all four in ECR before the run can succeed.

## M-1 (Medium): a hand-started publish of an older commit is recorded as main's head

Docs' publish workflow, on `workflow_dispatch` with the `sha` input, builds **that input commit**. But the run's
`head_sha` (what the API returns) is main's head when it was dispatched. `artifact_images` labels the digest
`testing-sha-<run.head_sha>`. So publishing an older commit X while main is at Y makes the resolver believe X's image
is Y's build. CD then deploys X, and the pins, step summary and reports say Y. Y's real build is later skipped as
"same commit", until main moves again. Testing can therefore run older code, possibly missing a security fix,
while the records say it has it.

(With ECR the real tag `testing-sha-<X>` was read, so this did not arise before #341.)

**Fix:** have the Docs workflow write the source commit into the digest artifact (a second line, or `<target>.sha`).
The resolver then takes the commit from there and requires it to be on main. Until that lands, accept only
`workflow_run` runs for Docs in `artifact_images`, where `head_sha` is the built commit.

## L-1 (Low): an artifact can be replaced later in the same run

Every step of a run holds the runtime token that uploads artifacts, and `upload-artifact` v4 can overwrite by name.
The `release-smoke` job runs after `pull-identity` and installs repository dependencies. A compromised dependency
there could replace `digest-api` with another digest. The result is bounded to an existing, non-withdrawn
`munaxa-docs/api` image, and the same compromise could already poison the build. **Optional fix:** take the refs from
`release-smoke-images` too, and require both to agree.

## L-2 (Low, hardening): download limits

The redirect target is checked only for `https://`. Allow only GitHub's artifact storage hosts. The download is
capped at 1 MiB, but `z.read(name)` decompresses the member with no limit. Check `ZipInfo.file_size` (a few KB)
before reading.

## Re-review (platform#341 `97f9ddb`, munaxa-docs#201), about 20:50 UTC

- **M-1 fixed.** munaxa-docs#201 writes `digests/<target>.sha` (and `antivirus.sha`) from the job's `SHA`. That is
  the `source` job's resolved commit, meaning the `sha` input on a dispatch. It uploads the file in the same
  `digest-<target>` artifact; both files sit at the zip root. The resolver now takes the commit only from that file
  and skips artifacts without it. A malformed commit is refused. In addition, `published()` still needs a
  successful run whose `head_sha` equals the commit, so a dispatched publish of an older commit is skipped, not
  mislabelled (fails safe).
- **L-2 fixed.** The download host must end in `.blob.core.windows.net` or `.actions.githubusercontent.com` (the
  `Location` comes from api.github.com over TLS), and each member is capped at 4 KiB through `ZipInfo.file_size`
  before it is read.
- **L-1** is a residual (Low), as proposed.

**Result after re-review: 0 Critical, 0 High, 0 Medium open; L-1 residual.** munaxa-docs#201 must merge for Docs to
deploy automatically; until it does, Docs artifacts carry no `.sha` file and Docs keeps its current images.

## Hand-off

Findings were sent to the builder thread "Build continuous deployment to Testing". M-1 should be fixed (or Docs limited
to `workflow_run`) before #341 merges.
