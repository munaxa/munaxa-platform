#!/usr/bin/env python3
"""Testing's image pins file (report 2026-12-03-testing-continuous-deployment).

Testing's running image digests live in the state bucket, s3://munaxa-shared-tfstate-<account>/
nonprod/testing-images.json, written only by testing-deploy.yml after a successful apply. Every
nonprod plan (aws-session.yml, aws-terraform.yml, testing-deploy.yml) passes it as the last
-var-file, so it overrides the images map of envs/nonprod.tfvars and no plan ever reverts a
deployment. Before the first deployment the file does not exist and the tfvars map is used.

    pins.py seed <nonprod.tfvars> <out.json>   the tfvars images map as a pins file
    pins.py tfvars <pins.json> <out.tfvars.json>   the -var-file form: {"images": {...}}
    pins.py check <pins.json>                  exit 1 unless every pin is an ECR digest of this account
    pins.py fill <pins.json> <nonprod.tfvars>  in place: a key the recorded pins lack or leave empty
                                               takes the tfvars value (how a new image enters Testing)
"""

import json
import re
import sys

PIN_RE = re.compile(r"^229251310592\.dkr\.ecr\.eu-central-1\.amazonaws\.com/munaxa-[a-z]+/[a-z-]+@sha256:[0-9a-f]{64}$")
# Each key and the one ECR repository its digest must come from (review L-2).
REPOS = {
    "identity_api": "munaxa-identity/api", "identity_migrate": "munaxa-identity/migrate",
    "control_api": "munaxa-control/api", "control_migrate": "munaxa-control/migrate", "control_portal": "munaxa-control/portal",
    "docs_api": "munaxa-docs/api", "docs_web": "munaxa-docs/web", "docs_antivirus": "munaxa-docs/antivirus",
    "docs_migrate": "munaxa-docs/migrate",
    "work_api": "munaxa-work/api", "work_admin": "munaxa-work/admin", "work_migrate": "munaxa-work/migrate",
    "work_employee_portal": "munaxa-work/employee-portal", "work_manager_portal": "munaxa-work/manager-portal",
    "school_api": "munaxa-school/api", "school_admin": "munaxa-school/admin", "school_migrate": "munaxa-school/migrate",
}
KEYS = list(REPOS)
REGISTRY = "229251310592.dkr.ecr.eu-central-1.amazonaws.com"


def seed(tfvars_text):
    m = re.search(r"(?ms)^images = \{\n(.*?)^\}", tfvars_text)
    if not m:
        raise ValueError("no images map in the tfvars file")
    images = {}
    for line in m.group(1).splitlines():
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        k = re.match(r'^([a-z_]+)\s*=\s*"([^"]*)"$', line)
        if not k:
            raise ValueError("unexpected line in the images map")
        images[k.group(1)] = k.group(2)
    return {"images": images}


def fill(pins, seeded):
    """The recorded pins, with every key they lack or leave empty taken from the tfvars map.

    The pins file is written only by a Testing deployment, so an image the stack gains later (the
    Work web portals, 6 Dec 2026) is not in it yet: its first digest comes from envs/nonprod.tfvars
    and enters Testing through an owner-approved apply. A recorded digest always wins over tfvars."""
    images = dict(pins.get("images") or {})
    for k in KEYS:
        if not images.get(k):
            images[k] = seeded["images"].get(k, "")
    return {"images": images}


def check(pins):
    images = pins.get("images")
    if not isinstance(images, dict) or sorted(images) != sorted(KEYS):
        return f"the pins file must hold exactly the stack's {len(KEYS)} image keys"
    bad = [k for k, v in images.items()
           if not isinstance(v, str) or (v and (not PIN_RE.match(v) or not v.startswith(f"{REGISTRY}/{REPOS[k]}@")))]
    if bad:
        return "not a digest of its own ECR repository: " + ", ".join(sorted(bad))
    return ""


def main(argv):
    if len(argv) == 4 and argv[1] == "fill":
        with open(argv[2], encoding="utf-8") as f:
            recorded = json.load(f)
        with open(argv[3], encoding="utf-8") as f:
            pins = fill(recorded, seed(f.read()))
        err = check(pins)
        if err:
            print(f"::error::{err}")
            return 1
        with open(argv[2], "w", encoding="utf-8") as f:
            json.dump(pins, f, indent=2, sort_keys=True)
            f.write("\n")
        return 0
    if len(argv) >= 2 and argv[1] == "seed" and len(argv) == 4:
        with open(argv[2], encoding="utf-8") as f:
            pins = seed(f.read())
    elif len(argv) >= 2 and argv[1] in ("tfvars", "check") and len(argv) == (4 if argv[1] == "tfvars" else 3):
        with open(argv[2], encoding="utf-8") as f:
            pins = json.load(f)
    else:
        print(__doc__.split("\n\n")[2], file=sys.stderr)
        return 2
    err = check(pins)
    if err:
        print(f"::error::{err}")
        return 1
    if argv[1] == "check":
        return 0
    with open(argv[3], "w", encoding="utf-8") as f:
        json.dump({"images": {k: pins["images"][k] for k in KEYS}}, f, indent=2, sort_keys=True)
        f.write("\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
