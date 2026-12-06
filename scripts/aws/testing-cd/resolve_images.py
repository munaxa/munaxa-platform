#!/usr/bin/env python3
"""Testing continuous deployment: which image digests Testing should run now.

Report 2026-12-03-testing-continuous-deployment. Run by .github/workflows/testing-deploy.yml.

    resolve_images.py <current-pins.json> <new-pins.json>

<current-pins.json> is what Testing runs now: {"images": {"identity_api": "<ecr>@sha256:..", ...}}
(the state bucket's nonprod/testing-images.json, or, before the first deployment, the images map of
envs/nonprod.tfvars). <new-pins.json> gets the same shape plus "changed" (per product, from and to
commit) and "migrate_changed" (the products whose migrate image changed).

A product moves to a new commit only when ALL of these hold, else it keeps its current images:

  1. ECR has every one of the product's images tagged testing-sha-<commit>[suffix]. Only the
     product's publish-images-testing.yml on main can push those tags (the publisher role's trust:
     environment image-testing, refs/heads/main, that workflow file), and only after its CI passed,
     the image was verified and its HIGH/CRITICAL scan was clean. Tags are immutable.
  2. The product's publish-images-testing.yml has a SUCCESSFUL run for that commit (so a run whose
     last verification failed after the push, which leaves an image in ECR, is never deployed).
  3. The commit is on the product repository's main.
  4. The commit is newer than the one Testing runs (main has moved forward from it): Testing never
     goes back to an older build, even if an older publish finishes last.

The newest commit (by push time) that passes wins. Reads only: `aws ecr describe-images` (the CD
deployer may, deployer_read ImageMetadata) and the public GitHub REST API with the job's token. Docs is
the exception: its ECR repositories carry Docs Production tags, which every deployer guardrail refuses,
so its digests come from the digest-<target> artifacts of its successful publish runs (DOCS_ARTIFACTS).
Never prints a credential; digests and commits are public (they were in envs/nonprod.tfvars).
"""

import io
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import zipfile

REGISTRY = "229251310592.dkr.ecr.eu-central-1.amazonaws.com"
OWNER = "munaxa"
WORKFLOW = "publish-images-testing.yml"
MAX_CANDIDATES = 5
# How each product's publish-images-testing.yml starts (re-review N-1): after its CI (workflow_run),
# or on push to main for School, whose workflow runs its own checks; by hand from main in all.
PUBLISH_EVENTS = {
    "munaxa-identity": ("workflow_run", "workflow_dispatch"),
    "munaxa-control": ("workflow_run", "workflow_dispatch"),
    "munaxa-docs": ("workflow_run", "workflow_dispatch"),
    "munaxa-work": ("workflow_run", "workflow_dispatch"),
    "munaxa-school": ("push", "workflow_dispatch"),
}  # newest commits tried per product; older ones wait for the next run

# product -> (repository, {pin key: (ECR repository, tag suffix)}). Every pin key of the stack's
# images variable appears exactly once.
PRODUCTS = {
    "identity": ("munaxa-identity", {
        "identity_api": ("munaxa-identity/api", ""),
        "identity_migrate": ("munaxa-identity/migrate", ""),
    }),
    "control": ("munaxa-control", {
        "control_api": ("munaxa-control/api", ""),
        "control_migrate": ("munaxa-control/migrate", ""),
        "control_portal": ("munaxa-control/portal", ""),
    }),
    "docs": ("munaxa-docs", {
        "docs_api": ("munaxa-docs/api", ""),
        "docs_web": ("munaxa-docs/web", ""),
        "docs_antivirus": ("munaxa-docs/antivirus", ""),
        "docs_migrate": ("munaxa-docs/migrate", ""),
    }),
    "work": ("munaxa-work", {
        "work_api": ("munaxa-work/api", ""),
        "work_admin": ("munaxa-work/admin", ""),
        "work_migrate": ("munaxa-work/migrate", ""),
        "work_employee_portal": ("munaxa-work/employee-portal", ""),
        "work_manager_portal": ("munaxa-work/manager-portal", ""),
    }),
    "school": ("munaxa-school", {
        "school_api": ("munaxa-school/api", ""),
        "school_admin": ("munaxa-school/admin", "-nonprod"),
        "school_migrate": ("munaxa-school/migrate", ""),
    }),
}
PIN_KEYS = [k for _, (_, imgs) in PRODUCTS.items() for k in imgs]
PIN_RE = re.compile(r"^229251310592\.dkr\.ecr\.eu-central-1\.amazonaws\.com/munaxa-[a-z]+/[a-z-]+@sha256:[0-9a-f]{64}$")
SHA_RE = re.compile(r"^[0-9a-f]{40}$")


class Refuse(Exception):
    pass


# --- I/O, replaced by the tests -------------------------------------------------------------------

def ecr_images(repository):
    """[(tags, digest, pushed_at_text)] for the repository's tagged images."""
    out = subprocess.run(
        ["aws", "ecr", "describe-images", "--repository-name", repository, "--filter", "tagStatus=TAGGED",
         "--query", "imageDetails[].[imageTags, imageDigest, imagePushedAt]", "--output", "json"],
        check=True, capture_output=True, text=True).stdout
    return [(t or [], d, str(p)) for t, d, p in json.loads(out or "[]")]


def _gh_request(path):
    return urllib.request.Request("https://api.github.com" + path, headers={
        "Accept": "application/vnd.github+json", "X-GitHub-Api-Version": "2022-11-28",
        "Authorization": "Bearer " + os.environ["GITHUB_TOKEN"], "User-Agent": "munaxa-testing-cd"})


def github(path):
    try:
        with urllib.request.urlopen(_gh_request(path), timeout=30) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise


# Where GitHub redirects an artifact download (review 02 L-2).
ARTIFACT_HOSTS = (".blob.core.windows.net", ".actions.githubusercontent.com")


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def artifact_file(repo, artifact_id, name):
    """The text of one file in a workflow artifact (the zip GitHub redirects to; the token is sent
    to api.github.com only, never to the storage URL it redirects to)."""
    try:
        urllib.request.build_opener(_NoRedirect).open(
            _gh_request(f"/repos/{OWNER}/{repo}/actions/artifacts/{artifact_id}/zip"), timeout=30)
        raise Refuse(f"artifact {artifact_id} of {repo}: no download redirect")
    except urllib.error.HTTPError as e:
        if e.code not in (302, 303, 307):
            raise
        location = e.headers["Location"]
    host = urllib.parse.urlsplit(location).hostname or ""
    if not (location.startswith("https://") and host.endswith(ARTIFACT_HOSTS)):
        raise Refuse(f"artifact {artifact_id} of {repo}: unexpected download location")
    with urllib.request.urlopen(urllib.request.Request(location, headers={"User-Agent": "munaxa-testing-cd"}),
                                timeout=30) as r:
        data = r.read(1 << 20)
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        try:
            info = z.getinfo(name)
        except KeyError:
            return None
        if info.file_size > 4096:
            raise Refuse(f"artifact {artifact_id} of {repo}: {name} is too large")
        return z.read(info).decode("utf-8")


# --- Docs: digests from its publish runs, not from ECR ---------------------------------------------
# The munaxa-docs/* ECR repositories were created by the Docs Terraform and carry Project =
# MunaxaDocs, Environment = Production. Every deployer's guardrails refuse any action on such a
# resource (NeverMunaxaDocsProductionByTag, NeverAnotherProjectByTag), DescribeImages included, and
# that control stays. So for Docs the digest of each testing-sha-<commit> image is read from the
# digest-<target> artifact that the same successful publish-images-testing.yml run on main wrote
# right after it pushed and verified the image (file <target>: "<registry>/<repository>@sha256:..",
# file <target>.sha: the source commit the image was built from). The commit is read from that file,
# never from the run's head_sha: a dispatched run builds its `sha` input while its head_sha is main's
# head (review 02 M-1). An artifact without the .sha file (before munaxa-docs recorded it) is skipped.
DOCS_ARTIFACTS = {
    "munaxa-docs/api": ("digest-api", "api"),
    "munaxa-docs/web": ("digest-web", "web"),
    "munaxa-docs/migrate": ("digest-migrate", "migrate"),
    "munaxa-docs/antivirus": ("digest-antivirus", "antivirus"),
}
DOCS_RUNS = 10  # newest successful publish runs read; older builds are never newer than these


def _publish_run_ok(repo, run):
    return (run.get("conclusion") == "success" and run.get("head_branch") == "main"
            and SHA_RE.match(run.get("head_sha") or "")
            and run.get("path") == f".github/workflows/{WORKFLOW}"
            and run.get("event") in PUBLISH_EVENTS.get(repo, ())
            and (run.get("head_repository") or {}).get("full_name") == f"{OWNER}/{repo}"
            and (run.get("repository") or {}).get("full_name") == f"{OWNER}/{repo}")


def artifact_images(repository, gh=github, read=artifact_file, _runs={}):
    """[(tags, digest, pushed_at_text)] like ecr_images, for a Docs repository, from the artifacts
    of munaxa-docs' successful publish runs on main."""
    repo = "munaxa-docs"
    name, member = DOCS_ARTIFACTS[repository]
    if repo not in _runs:
        r = gh(f"/repos/{OWNER}/{repo}/actions/workflows/{WORKFLOW}/runs?branch=main&status=success&per_page={DOCS_RUNS}")
        _runs[repo] = [run for run in (r or {}).get("workflow_runs", []) if _publish_run_ok(repo, run)]
    out = []
    for run in _runs[repo]:
        a = gh(f"/repos/{OWNER}/{repo}/actions/runs/{run['id']}/artifacts?name={name}")
        arts = [x for x in (a or {}).get("artifacts", []) if x.get("name") == name and not x.get("expired")
                and (x.get("workflow_run") or {}).get("id") == run["id"]]
        if len(arts) != 1:
            continue  # a run that published nothing (documentation only) or lost its artifact
        commit = (read(repo, arts[0]["id"], member + ".sha") or "").strip()
        if not commit:
            continue  # recorded before the source commit was written: never guess it
        if not SHA_RE.match(commit):
            raise Refuse(f"{name} of run {run['id']}: not a commit")
        line = (read(repo, arts[0]["id"], member) or "").strip()
        prefix = f"{REGISTRY}/{repository}@"
        if not (line.startswith(prefix) and PIN_RE.match(line)):
            raise Refuse(f"{name} of run {run['id']}: not a digest of {repository}")
        out.append(([f"testing-sha-{commit}"], line[len(prefix):], str(run.get("updated_at") or "")))
    return out


def registry_images(repository):
    if repository in DOCS_ARTIFACTS:
        return artifact_images(repository)
    return ecr_images(repository)


# --- Logic ---------------------------------------------------------------------------------------

def tagged_commits(repository, suffix, images=registry_images):
    """{commit: (digest, pushed_at)} for testing-sha-<commit><suffix> tags, and {digest: commit}."""
    tag_re = re.compile(r"^testing-sha-([0-9a-f]{40})" + re.escape(suffix) + r"$")
    by_commit, by_digest = {}, {}
    for tags, digest, pushed in images(repository):
        for t in tags:
            m = tag_re.match(t)
            if m:
                by_commit[m.group(1)] = (digest, pushed)
                by_digest[digest] = m.group(1)
    return by_commit, by_digest


def on_main(repo, commit, gh):
    c = gh(f"/repos/{OWNER}/{repo}/compare/{commit}...main")
    return bool(c) and c.get("status") in ("ahead", "identical")


def newer_than(repo, current, candidate, gh):
    """True when candidate is strictly after current on main (current is its ancestor)."""
    if current == candidate:
        return False
    c = gh(f"/repos/{OWNER}/{repo}/compare/{current}...{candidate}")
    return bool(c) and c.get("status") == "ahead"


def published(repo, commit, gh):
    """A successful run of the product's own publish-images-testing.yml, on main, for this commit,
    started the way that product's workflow starts (PUBLISH_EVENTS), in the product's repository
    (review L-4, N-1)."""
    r = gh(f"/repos/{OWNER}/{repo}/actions/workflows/{WORKFLOW}/runs?head_sha={commit}&status=success&per_page=20")
    return bool(r) and any(
        run.get("head_sha") == commit and run.get("conclusion") == "success" and run.get("head_branch") == "main"
        and run.get("path") == f".github/workflows/{WORKFLOW}"
        and run.get("event") in PUBLISH_EVENTS.get(repo, ())
        and (run.get("head_repository") or {}).get("full_name") == f"{OWNER}/{repo}"
        and (run.get("repository") or {}).get("full_name") == f"{OWNER}/{repo}"
        for run in r.get("workflow_runs", []))


def resolve(current, images=registry_images, gh=github, log=print):
    cur = current.get("images", {})
    missing = [k for k in PIN_KEYS if k not in cur]
    if missing:
        raise Refuse("current pins lack " + ", ".join(missing))
    for k in PIN_KEYS:
        if cur[k] and not PIN_RE.match(cur[k]):
            raise Refuse(f"current pin {k} is not an ECR digest of this account")
    new = dict(cur)
    changed, migrate_changed = {}, []
    for product, (repo, all_imgs) in PRODUCTS.items():
        # An image Testing does not run yet (empty pin, e.g. a new service) is never started here:
        # starting it is a Terraform change that needs the owner's Approve, and plan_guard refuses it.
        # Leaving it out also keeps its product deploying before its ECR repository exists.
        imgs = {k: v for k, v in all_imgs.items() if cur[k]}
        if not imgs:
            continue
        tables = {k: tagged_commits(ecr, suffix, images) for k, (ecr, suffix) in imgs.items()}
        # The commit Testing runs now, read from the current api digest's own tag (unknown when the
        # current image has no testing-sha tag, e.g. a release build).
        first = next(iter(imgs))
        cur_digest = cur[first].split("@", 1)[1] if cur[first] else ""
        current_commit = tables[first][1].get(cur_digest)
        complete = set.intersection(*(set(t[0]) for t in tables.values()))
        ordered = sorted(complete, key=lambda c: max(t[0][c][1] for t in tables.values()), reverse=True)
        chosen = None
        for commit in ordered[:MAX_CANDIDATES]:
            if not SHA_RE.match(commit) or commit == current_commit:
                break  # nothing newer than what runs
            if current_commit and not newer_than(repo, current_commit, commit, gh):
                log(f"{product}: {commit[:7]} is not newer than the running {current_commit[:7]}; skipped")
                continue
            if not on_main(repo, commit, gh):
                log(f"{product}: {commit[:7]} is not on main; skipped")
                continue
            if not published(repo, commit, gh):
                log(f"{product}: {commit[:7]} has no successful {WORKFLOW} run; skipped")
                continue
            chosen = commit
            break
        if not chosen:
            log(f"{product}: stays at {current_commit[:7] if current_commit else 'its current images'}")
            continue
        for k, (ecr, _) in imgs.items():
            pin = f"{REGISTRY}/{ecr}@{tables[k][0][chosen][0]}"
            if not PIN_RE.match(pin):
                raise Refuse(f"{k}: resolved pin is malformed")
            if pin != cur[k]:
                new[k] = pin
                if k.endswith("_migrate"):
                    migrate_changed.append(product)
        if any(new[k] != cur[k] for k in imgs):
            changed[product] = {"from": current_commit, "to": chosen}
            log(f"{product}: {current_commit[:7] if current_commit else 'unknown'} -> {chosen[:7]}")
    return {"images": new, "changed": changed, "migrate_changed": sorted(set(migrate_changed))}


def main(argv):
    if len(argv) != 3:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    with open(argv[1], encoding="utf-8") as f:
        current = json.load(f)
    try:
        out = resolve(current)
    except Refuse as e:
        print(f"::error::{e}")
        return 1
    with open(argv[2], "w", encoding="utf-8") as f:
        json.dump(out, f, indent=2, sort_keys=True)
        f.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
