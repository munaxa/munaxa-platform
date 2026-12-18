# Addendum 01: security review fixes and merges (18 Dec 2026)

The independent review ([2026-12-17-docs-work-cloud-setup-security-review](../2026-12-17-docs-work-cloud-setup-security-review/)) found 0 Critical, 0 High, 2 Medium, 6 Low and 5 Info. All Medium and Low findings were fixed or accepted, and the reviewer's re-check (its addendum 01, platform#501) found **0 open Critical, High or Medium**.

## Fixes

| Finding | Fix | Where |
| --- | --- | --- |
| M-1 Docs reuses an existing database | Slugs that are a catalogue tenant, or whose database name would be `postgres`, `template0`, `template1`, the directory or a catalogue tenant's database, are refused as `SLUG_TAKEN` before Identity is touched. The directory row is marked `database_claimed` before `CREATE DATABASE`; a database that exists without that mark gives `DATABASE_EXISTS`. Live-checked. | docs#203 657e246 |
| M-2 Work owner who already uses Work | The company function reuses the person's active workforce user and adds only the membership. | work#187 27d899d |
| L-1 issuer not checked | The binding issuer must be an https URL. Partly fixed: a separate database role for the worker goes into the Terraform step. | work#187 |
| L-2 `org` check skippable mid-refresh | The organisation is kept with the pending sign-in; sign-in fails closed if it is missing, changed, or the `org` claim differs. | docs#203 |
| L-3 closing not immediate | The last good directory answer is served for 5 minutes at most. | docs#203 |
| L-4 one bad row blocks all | Only the bad row is left out, with a warning. | docs#203 |
| L-5 refused owner still changes the organisation | Administrator check before any write and again after; one setup per organisation at a time (503 `try_again`). | identity#85 5b77e52 |
| L-6 egress of the long-running task | Accepted; the egress limit is written in ADR-0027 for the Terraform security groups. | docs#203 |
| Info I-A (re-check) | Older directories get the `database_claimed` column by `ALTER TABLE ... ADD COLUMN IF NOT EXISTS`. | docs#203 e487b5b |
| Info I-B (re-check) | Left as is: an active workforce user with no active membership still gives `PERSON_EXISTS` (safe refusal). | - |

## Merged (18 Dec 2026, about 00:35 UTC)

- munaxa-identity#85 as 971af58
- munaxa-work#187 as 4d450f8
- munaxa-control#31 as 57b624a (Control redesign + cloud setup offered for School, Work and Docs)

## Not merged yet

- munaxa-docs#203 waits for munaxa-docs#202 (Node 22.24.0 and vite 7.3.8). Docs `main` is red on the audit and image checks for reasons outside this work; docs#202 is itself still red on the antivirus image (Ubuntu `login`/`passwd` CVE-2026-150246, no Ubuntu fix yet). Until docs#203 merges, Control offers a Docs cloud customer, but no Docs task picks it up, so Control shows it as waiting.

## Still to do at the next Testing start (owner yes needed)

Terraform for the Docs directory database, the `docs-cloud-setup` task (with the egress limit), the Work cloud setup worker's own database role, the Identity `work-*` and `docs-*` clients, and new Identity, Work, Docs and Control images. Settings are listed in the main report.
