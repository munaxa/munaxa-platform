# Testing brought up with the latest main of every product (30 Nov 2026)

Owner request: Tamer, 30 Nov 2026 08:56 UTC, "Go": bring the nonprod Testing environment back up with
all the latest merged code, so he can test Docs, Work and School as a customer would.

## In plain words

Every product in Testing now runs the code that is on `main` today. Nothing new was switched on:
features that still need a setting or a secret (listed at the end) stay off until Tamer says yes.

## 1. The re-pin (this PR)

Images were already published automatically by each repository's `publish-images-testing.yml`
after its last merge. Each digest below was checked in ECR on 30 Nov 09:02 UTC with the root
connector (tag `testing-<sha>` present). All were published under the Testing-only OpenSSL
exception D-SSL-2026-11 and are listed in `infra/aws/stack/dssl-exception.tf`.

| Product | main head | Images | Publish run |
| --- | --- | --- | --- |
| Identity | `e86abe9` | api `769cc600…`, migrate `3065c906…` | 46373816202 |
| Control | `b4733e7` | api `fd6fa601…`, migrate `de9130f1…`, portal `89fbe7ff…` | 46312804046 |
| Docs | `0fdb7af` | api `5774e55e…`, web `f76af7eb…`, migrate `be45ad72…` (antivirus unchanged) | 45898656681 |
| Work | `b7764d1` | api `870b9c11…`, admin `a434bb70…`, migrate `aa317504…` | 46377228617 |
| School | `d581fd2` | api `49d06d95…`, admin `-nonprod` `97802a3b…`, migrate `f5ba2308…` | 46374255220 |

Files: `envs/nonprod.tfvars` (images), `dssl-exception.tf` (14 digests added),
`envs/nonprod.stage-e-tasks.json` and `scripts/aws/connector/e1-task-guard.py` (manifest images),
`envs/nonprod.expected-changes.json` (declaration).

The declaration keeps the 10 task definitions of the test-school switch (platform#237, merged but
not yet applied) and adds 10 more for the new images: **20 task definitions replaced, nothing
else** (no create, destroy, IAM, secret, ECS service or ALB change).

Startup check: no new image needs a setting Testing lacks. Identity's new organisation role API is
already `disabled` in Testing, native app sign-in defaults to off, and the grant transport is stated
(`embed`/`accept`, platform#234). Docs keeps password sign-in, because no Identity client for Docs
is configured (`docs.tf` `docs_password_sign_in`).

**Deadline:** the D-SSL exception expires 2026-12-01T00:00:00Z (03:00 on 1 Dec in Amman). From then
the guard refuses a Testing `up` with these images, so this session ends before then.

## 2. Session log

(Filled in as the session runs.)
