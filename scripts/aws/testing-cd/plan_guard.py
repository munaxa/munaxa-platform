#!/usr/bin/env python3
"""Testing continuous deployment: refuse any plan that changes more than image digests.

Report 2026-12-03-testing-continuous-deployment. testing-deploy.yml applies without the owner's
approval click, so the plan it applies must be nothing but new images:

    plan_guard.py <plan.json> --pins <pins.json> [--services]

  - aws_ecs_task_definition replaced (delete + create): every attribute Terraform knows before the
    apply is unchanged, and in container_definitions only `image` may differ; every image that
    changes becomes an ECR digest of this account's munaxa-* repositories, of the SAME repository
    as before, and one of the pins being deployed (review L-1).
  - with --services (Testing is up): aws_ecs_service updated in place, and only its task_definition.
  - nothing else at all: no create, no destroy, no IAM, network, secret, database, ALB or any other
    resource. Such a change goes through the reviewed aws-terraform.yml path and its approval.

<plan.json> is `terraform show -json tfplan`. Prints addresses and verdicts only (the repository's
logs are public): never an attribute value. Exit 0 = allowed, 1 = refused, 2 = usage.
"""

import json
import re
import sys

PIN_RE = re.compile(r"^229251310592\.dkr\.ecr\.eu-central-1\.amazonaws\.com/munaxa-[a-z]+/[a-z-]+@sha256:[0-9a-f]{64}$")
REPLACE = (["delete", "create"], ["create", "delete"])
# Computed by AWS for a new revision; never set by configuration.
TD_COMPUTED = {"arn", "arn_without_revision", "id", "revision"}
# Optional and computed in the AWS provider, never set by the stack: on a replacement the provider
# plans them unknown, and AWS fills its default. Allowed to be unknown only while the old revision
# holds that default (a known change is still refused below). First real run, 3 Dec 2026.
TD_PROVIDER_DEFAULTS = {"enable_fault_injection": (False, None)}
# The same for a volume's configure_at_launch (Optional+Computed, never set by the stack): state
# holds false, the replacement plans it unknown. First Identity deploy, identity-probe's hand-off
# volume, 6 Dec 2026. Only false may drop out; true (a volume configured at launch) still counts.
VOLUME_PROVIDER_DEFAULTS = {"configure_at_launch": False}


def _volumes(v):
    """A task definition's volumes with the provider defaults above left out."""
    if not isinstance(v, list):
        return v
    return [{k: x for k, x in vol.items() if not (k in VOLUME_PROVIDER_DEFAULTS and x in (VOLUME_PROVIDER_DEFAULTS[k], None))}
            if isinstance(vol, dict) else vol for vol in v]


def _differing_keys(before, after):
    """Names (never values) of the keys that differ inside a list of blocks, for the refusal."""
    if not (isinstance(before, list) and isinstance(after, list)):
        return ""
    keys = set()
    for b, a in zip(before, after):
        if isinstance(b, dict) and isinstance(a, dict):
            keys |= {k for k in set(b) | set(a) if _norm({"v": b.get(k)}) != _norm({"v": a.get(k)})}
    if len(before) != len(after):
        keys.add("(number of blocks)")
    return f" ({', '.join(sorted(keys))})" if keys else ""


def _norm(v):
    """Terraform's state and its rendered configuration can spell the same container definition
    differently (empty lists, null fields, list order of name/value pairs); compare them normalized."""
    if isinstance(v, dict):
        out = {k: _norm(x) for k, x in v.items()}
        return {k: x for k, x in out.items() if x not in (None, [], {}, "")}
    if isinstance(v, list):
        items = [_norm(x) for x in v]
        if all(isinstance(x, dict) and "name" in x for x in items):
            items = sorted(items, key=lambda x: str(x["name"]))
        return items
    return v


def _containers(text):
    try:
        cs = json.loads(text) if isinstance(text, str) else text
    except ValueError:
        return None
    return cs if isinstance(cs, list) and all(isinstance(c, dict) for c in cs) else None


def _repo(image):
    return str(image).split("@", 1)[0]


def check_task_definition(rc, allowed_images):
    ch = rc["change"]
    if ch["actions"] not in REPLACE:
        return "not a replacement"
    before, after, unknown = ch.get("before") or {}, ch.get("after") or {}, ch.get("after_unknown") or {}
    problems = []  # every attribute at once, so one refused run names them all
    for k in sorted(set(before) | set(after) | {k for k, v in unknown.items() if v is True}):
        if k in TD_COMPUTED or k == "container_definitions":
            continue
        if unknown.get(k) is True:
            if k in TD_PROVIDER_DEFAULTS and k not in after and before.get(k) in TD_PROVIDER_DEFAULTS[k]:
                continue
            problems.append(f"attribute {k} becomes unknown")
        else:
            b_val, a_val = before.get(k), after.get(k)
            if k == "volume":
                b_val, a_val = _volumes(b_val), _volumes(a_val)
            if _norm({"v": b_val}) != _norm({"v": a_val}):
                # Empty and unset are the same (state "" / {} against a planned null: first real runs).
                problems.append(f"attribute {k} changes{_differing_keys(b_val, a_val)}")
    if problems:
        return "; ".join(problems)
    if unknown.get("container_definitions") is True:
        return "container definitions become unknown"
    b, a = _containers(before.get("container_definitions")), _containers(after.get("container_definitions"))
    if b is None or a is None or len(a) != len(b):
        return "container definitions are unreadable or change in number"
    b_by = {c.get("name"): c for c in b}
    a_by = {c.get("name"): c for c in a}
    if set(b_by) != set(a_by) or len(b_by) != len(b):
        return "container names change"
    images_changed = 0
    for name, ac in a_by.items():
        bc = b_by[name]
        if _norm({k: v for k, v in ac.items() if k != "image"}) != _norm({k: v for k, v in bc.items() if k != "image"}):
            return f"container {name} changes more than its image"
        if ac.get("image") != bc.get("image"):
            if not PIN_RE.match(str(ac.get("image", ""))):
                return f"container {name} gets an image that is not an ECR digest of this account"
            if _repo(ac.get("image")) != _repo(bc.get("image")):
                return f"container {name} moves to another image repository"
            if ac.get("image") not in allowed_images:
                return f"container {name} gets an image that is not one of the pins being deployed"
            images_changed += 1
    if images_changed == 0:
        return "replaced without an image change"
    return ""


def check_service(rc):
    ch = rc["change"]
    if ch["actions"] != ["update"]:
        return "not an in-place update"
    before, after, unknown = ch.get("before") or {}, ch.get("after") or {}, ch.get("after_unknown") or {}
    changed = {k for k in set(before) | set(after) if before.get(k) != after.get(k) and unknown.get(k) is not True}
    changed |= {k for k, v in unknown.items() if v is True}
    extra = sorted(changed - {"task_definition"})
    if extra:
        return "changes " + ", ".join(extra)
    return ""


def guard(plan, services, allowed_images):
    refusals, allowed = [], []
    for rc in plan.get("resource_changes", []):
        actions = rc["change"]["actions"]
        if actions in (["no-op"], ["read"]):
            continue
        addr = rc["address"]
        if rc.get("mode") != "managed":
            refusals.append((addr, "not a managed resource"))
            continue
        if rc["type"] == "aws_ecs_task_definition":
            why = check_task_definition(rc, allowed_images)
        elif rc["type"] == "aws_ecs_service" and services:
            why = check_service(rc)
        else:
            why = "only task definitions" + (" and services" if services else "") + " may change"
        (refusals if why else allowed).append((addr, why))
    return allowed, refusals


def main(argv):
    args = argv[1:]
    services = "--services" in args
    args = [a for a in args if a != "--services"]
    if len(args) != 3 or args[1] != "--pins":
        print(__doc__.split("\n\n")[2], file=sys.stderr)
        return 2
    with open(args[0], encoding="utf-8") as f:
        plan = json.load(f)
    with open(args[2], encoding="utf-8") as f:
        allowed_images = set(json.load(f)["images"].values()) - {""}
    allowed, refusals = guard(plan, services, allowed_images)
    for addr, _ in allowed:
        print(f"allowed   {addr}")
    for addr, why in refusals:
        print(f"REFUSED   {addr}: {why}")
    if refusals:
        print("::error::the plan changes more than images: this change needs the reviewed aws-terraform.yml apply (owner approval)")
        return 1
    print(f"Plan guard: {len(allowed)} image change(s), nothing else.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
