#!/usr/bin/env python3
"""Testing continuous deployment: run the products' database migrations in the nonprod cluster.

Report 2026-12-03-testing-continuous-deployment. Used by testing-deploy.yml (after a new migrate
image while Testing is up) and by aws-session.yml (after every `up`; each migration skips what is
already applied).

    run_migrations.py <run_task_network.json> <pins.json> <product> [<product> ...]

<run_task_network.json> is `terraform output -json run_task_network` (subnets and groups; never
printed). For each product, in the order identity, control, docs, work, school: the latest ACTIVE
revision of munaxa-nonprod-<product>-migrate must run exactly the pinned migrate image, else it is
refused; then ONE RunTask (Fargate, the stack's public subnets, the product's migrate group, as the
connector guard e1-task-guard.py runs them), wait until it stops, and require exit code 0 from every
container. Stops at the first failure. Prints families, revisions, short task ids and exit codes only.
"""

import json
import subprocess
import sys
import time

CLUSTER = "munaxa-nonprod"
ORDER = ["identity", "control", "docs", "work", "school"]
WAIT_SECONDS = 1200
POLL_SECONDS = 15


def aws(*args):
    out = subprocess.run(["aws", *args, "--output", "json"], check=True, capture_output=True, text=True).stdout
    return json.loads(out or "{}")


def group_for(network, product):
    if product == "docs":
        return network.get("docs_migrate_group")
    return (network.get("migrate_groups") or {}).get(product)


def run_one(product, network, pins, call=aws, sleep=time.sleep, now=time.monotonic, run_id="local"):
    family = f"{CLUSTER}-{product}-migrate"
    expected = pins["images"].get(f"{product}_migrate", "")
    if not expected:
        return f"{family}: no migrate image pinned"
    group = group_for(network, product)
    subnets = network.get("subnets") or []
    if not group or not subnets:
        return f"{family}: no network for the task in the stack outputs"
    td = call("ecs", "describe-task-definition", "--task-definition", family)["taskDefinition"]
    if td.get("status") != "ACTIVE":
        return f"{family}: latest revision is not ACTIVE"
    images = [c.get("image") for c in td.get("containerDefinitions", [])]
    if expected not in images:
        return f"{family}:{td.get('revision')} does not run the pinned migrate image"
    net = {"awsvpcConfiguration": {"subnets": subnets, "securityGroups": [group], "assignPublicIp": "ENABLED"}}
    token = f"testing-cd-{run_id}-{product}"[:64]
    started = call("ecs", "run-task", "--cluster", CLUSTER, "--task-definition", td["taskDefinitionArn"],
                   "--launch-type", "FARGATE", "--count", "1", "--started-by", token[:36],
                   "--client-token", token, "--network-configuration", json.dumps(net))
    if started.get("failures") or len(started.get("tasks", [])) != 1:
        return f"{family}:{td.get('revision')} did not start"
    arn = started["tasks"][0]["taskArn"]
    short = arn.rsplit("/", 1)[-1][:8]
    print(f"{family}:{td.get('revision')} started (task {short})")
    deadline = now() + WAIT_SECONDS
    while True:
        task = call("ecs", "describe-tasks", "--cluster", CLUSTER, "--tasks", arn)["tasks"][0]
        if task.get("lastStatus") == "STOPPED":
            break
        if now() > deadline:
            return f"{family}: task {short} still running after {WAIT_SECONDS}s"
        sleep(POLL_SECONDS)
    codes = [c.get("exitCode") for c in task.get("containers", [])]
    print(f"{family}:{td.get('revision')} task {short} stopped, exit codes {codes}")
    if not codes or any(c != 0 for c in codes):
        return f"{family}: task {short} did not exit 0 ({task.get('stopCode', '')})"
    return ""


def main(argv, call=aws, **kw):
    if len(argv) < 4:
        print(__doc__.split("\n\n")[2], file=sys.stderr)
        return 2
    with open(argv[1], encoding="utf-8") as f:
        network = json.load(f)
    with open(argv[2], encoding="utf-8") as f:
        pins = json.load(f)
    products = argv[3:]
    unknown = [p for p in products if p not in ORDER]
    if unknown:
        print(f"::error::unknown product {unknown}")
        return 2
    for product in [p for p in ORDER if p in products]:
        err = run_one(product, network, pins, call=call, **kw)
        if err:
            print(f"::error::{err}")
            return 1
    print("Migrations: all exited 0.")
    return 0


if __name__ == "__main__":
    import os
    sys.exit(main(sys.argv, run_id=os.environ.get("GITHUB_RUN_ID", "local")))
