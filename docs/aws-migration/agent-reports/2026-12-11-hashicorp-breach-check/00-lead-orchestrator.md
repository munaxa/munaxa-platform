# HashiCorp breach (HCSEC-2026-64): is Munaxa exposed?

Date: 11 Dec 2026 (Amman), checked 10 Dec 2026 ~22:00 UTC. Read-only. Nothing was changed, revoked or deployed. Testing stayed off.

## Plain answer

**Munaxa is not affected by the HCP Terraform part of this breach, and no action is needed now.**
Munaxa never used HashiCorp's cloud service (HCP Terraform, formerly Terraform Cloud). We only use the free
Terraform program, which runs inside our own GitHub Actions and keeps its records in our own AWS S3 buckets.
There is no HCP Terraform account, token or trust to revoke. The Terraform program and AWS plug-in we use
were fixed to exact, checksummed versions in October, weeks before the attack.

## 1. The news [V]

The social post is broadly true.

- 5 Dec 2026: two HashiCorp GitHub bot accounts pushed secret-stealing code into 12 HashiCorp repositories; CI credentials leaked from at least 6 (Vault, Packer, developer portal, AWS/Google/Azure Terraform providers).
- 7 Dec: HashiCorp published security bulletin HCSEC-2026-64, paused new releases, rotated credentials incl. signing keys.
- 8 Dec: HashiCorp: no evidence the release signing key was stolen and no unauthorised release signing 4-8 Dec; provider releases (incl. AWS) verified.
- 9 Dec: HashiCorp found unauthorised access inside **HCP Terraform** (the hosted cloud service) and suspended it.
- HashiCorp says self-managed Terraform, Vault, Packer, Consul, Nomad, Boundary are not affected. Its advice: review logs, keep lock files, get providers only from the official registry, avoid automatic upgrades of HashiCorp software for now.

Sources: [HashiCorp bulletin HCSEC-2026-64](https://discuss.hashicorp.com/t/hcsec-2026-64-security-update-regarding-hashicorp-ci-systems-updated-december-9-2026/78844) (could not be fetched directly; content via the reports below),
[Help Net Security](https://www.helpnetsecurity.com/2026/12/10/hashicorp-hcp-terraform-breach-service-suspended/),
[BleepingComputer](https://www.bleepingcomputer.com/news/security/hashicorp-confirms-terraform-cloud-breach-suspends-services/),
[Aikido](https://www.aikido.dev/blog/hcp-terraform-unauthorized-access).

## 2. What Munaxa uses (all 7 repos on main) [V]

| Check | Result |
|---|---|
| HCP Terraform / Terraform Cloud (`cloud {}`, `backend "remote"`, `app.terraform.io`, `TF_API_TOKEN`, `TF_TOKEN_*`, `TFC_*`) | **None** in any repo |
| Where Terraform state lives | Our own S3 buckets in account 229251310592, KMS-encrypted (`backend "s3"` in munaxa-platform `infra/aws/*` and munaxa-docs `infra/terraform/*`) |
| HCP Vault / Packer / Consul / Nomad / other HCP services | **None** |
| GitHub secrets referenced by workflows | `CLOUDFLARE_*`, `DOCKERHUB_*`, `PLATFORM_PACKAGES_TOKEN`, `WORK_CATALOGUE_READ_TOKEN`, `DIRECT_DATABASE_URL`, `OPERATOR_CIDRS`, `GITHUB_TOKEN`. **No HashiCorp/Terraform Cloud token.** (Secret list API is blocked from this session; checked by reading the workflow files.) |
| AWS sign-in from CI | GitHub OIDC only (`token.actions.githubusercontent.com`), each role locked to one Munaxa repo + GitHub environment + owner id. **No trust to `app.terraform.io`** anywhere in Terraform code. |
| Terraform program | 1.16.5, exact version, pinned since 8 Oct 2026; owner CloudShell script checks its SHA-256 |
| AWS provider | 6.67.0 in `.terraform.lock.hcl` with hash, pinned since 4-30 Oct 2026 |
| `hashicorp/setup-terraform` GitHub Action | Pinned to commit `dfe3c3f8...` (v4.0.1) since 30 Oct 2026, not a moving tag |

Everything HashiCorp-made that we pull was fixed before the 5 Dec attack, and the lock-file hashes would refuse a swapped file.

## 3. Live AWS check [U]

The AWS connector sign-in had expired during this check, so the live IAM list (OIDC providers, role trusts) was **not** re-read today. The Terraform code that created them shows only the GitHub OIDC provider. Earlier reports also show no IAM users or keys. When the connector is signed in again, a 2-minute read-only re-check can confirm there is no `app.terraform.io` provider.

## 4. What to do [R]

- **No revoke, no OIDC cut needed**: the post's advice is for HCP Terraform customers; Munaxa is not one.
- Keep what we already do: exact Terraform version, lock files with hashes, setup-terraform pinned by commit. Don't bump Terraform, the AWS provider or setup-terraform until HashiCorp closes HCSEC-2026-64.
- Optional: re-run the live IAM check once the AWS connector is reconnected.
