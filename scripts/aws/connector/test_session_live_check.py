"""Tests for scripts/aws/session-live-check.sh and the `live` job in aws-session.yml.

Offline only: a stub `aws` on PATH answers from a fixture, and a stub `date` fixes "now" at
2026-11-29T10:00:00Z. No credential, no network, no AWS call.

    python3 -I -m unittest discover -s scripts/aws/connector -p 'test_*.py'
"""

import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
SCRIPT = os.path.join(ROOT, "scripts", "aws", "session-live-check.sh")
WORKFLOW = os.path.join(ROOT, ".github", "workflows", "aws-session.yml")
ACCOUNT = "229251310592"
NAME = "munaxa-nonprod-session-cleanup"
SM = f"arn:aws:states:eu-central-1:{ACCOUNT}:stateMachine:{NAME}"
ROLE = f"arn:aws:iam::{ACCOUNT}:role/munaxa-shared/munaxa-nonprod-session-backstop"
NOW = 1795946400  # 2026-11-29T10:00:00Z

STUB_AWS = r'''#!/usr/bin/env python3
import json, os, sys
fx = json.load(open(os.environ["STUB_FIXTURE"]))
args = sys.argv[1:]
with open(os.environ["STUB_LOG"], "a") as log:
    log.write(" ".join(a for a in args if not a.startswith("--") and a not in ("json", "eu-central-1")) + "\n")
def fail(code):
    sys.stderr.write(f"An error occurred ({code}) when calling the operation\n"); sys.exit(254)
def opt(n):
    return args[args.index(n) + 1] if n in args else None
if "get-caller-identity" in args:
    if fx.get("caller_error"): fail(fx["caller_error"])
    print(json.dumps({"Account": fx.get("account", "229251310592")})); sys.exit(0)
if "list-schedules" in args:
    if fx.get("list_error"): fail(fx["list_error"])
    if fx.get("list_malformed"): print("[]"); sys.exit(0)
    prefix = opt("--name-prefix") or ""
    print(json.dumps({"Schedules": [{"Name": n, "State": s["State"]} for n, s in fx["schedules"].items() if n.startswith(prefix)]})); sys.exit(0)
if "get-schedule" in args:
    name = opt("--name")
    if name in fx.get("get_errors", {}): fail(fx["get_errors"][name])
    if name not in fx["schedules"]: fail("ResourceNotFoundException")
    print(json.dumps(dict(fx["schedules"][name], Name=name))); sys.exit(0)
fail("UnknownOperation")
'''

STUB_DATE = f'''#!/bin/sh
if [ "$*" = "-u +%s" ]; then echo {NOW}; exit 0; fi
exec /bin/date "$@"
'''


def schedule(at, **over):
    s = {
        "State": "ENABLED",
        "ScheduleExpression": f"at({at})",
        "ScheduleExpressionTimezone": "UTC",
        "FlexibleTimeWindow": {"Mode": "OFF"},
        "ActionAfterCompletion": "DELETE",
        "Target": {"Arn": SM, "RoleArn": ROLE, "Input": json.dumps({"dryRun": False}),
                   "RetryPolicy": {"MaximumRetryAttempts": 3}},
    }
    s.update(over)
    return s


def armed_pair(h="2026-11-29T13:30:00", s="2026-11-29T14:00:00"):
    pn = f"{NAME}-p-" + h[:10].replace("-", "") + "t" + h[11:16].replace(":", "")
    sn = f"{NAME}-s-" + s[:10].replace("-", "") + "t" + s[11:16].replace(":", "")
    return {pn: schedule(h), sn: schedule(s)}, pn, sn


class LiveCheck(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        os.mkdir(os.path.join(self.dir, "bin"))
        for name, body in (("aws", STUB_AWS), ("date", STUB_DATE)):
            path = os.path.join(self.dir, "bin", name)
            with open(path, "w") as f:
                f.write(body)
            os.chmod(path, 0o755)

    def tearDown(self):
        shutil.rmtree(self.dir)

    def run_check(self, fixture):
        fx = os.path.join(self.dir, "fx.json")
        with open(fx, "w") as f:
            json.dump(fixture, f)
        log = os.path.join(self.dir, "log")
        out = os.path.join(self.dir, "github_output")
        open(log, "w").close()
        open(out, "w").close()
        env = dict(os.environ, PATH=os.path.join(self.dir, "bin") + os.pathsep + os.environ["PATH"],
                   STUB_FIXTURE=fx, STUB_LOG=log, GITHUB_OUTPUT=out)
        env.pop("GITHUB_STEP_SUMMARY", None)
        r = subprocess.run(["bash", SCRIPT], env=env, capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stderr)  # it never blocks a shutdown
        with open(out) as f:
            written = f.read()
        with open(log) as f:
            calls = f.read()
        return r.stdout, written, calls

    def assertLive(self, fixture, expected, reason=None):
        stdout, written, _ = self.run_check(fixture)
        self.assertIn(f"live={expected}", stdout)
        self.assertEqual(written.strip(), f"live={expected}")
        if reason:
            self.assertIn(f"reason={reason}", stdout)

    def test_an_armed_session_ahead_is_live(self):
        scheds, pn, sn = armed_pair()
        stdout, written, calls = self.run_check({"schedules": scheds})
        self.assertIn("live=true reason=SESSION_ARMED", stdout)
        self.assertIn(f"armed {pn} {sn}", stdout)
        self.assertEqual(written.strip(), "live=true")
        ops = {line.split()[1] for line in calls.splitlines() if line}
        self.assertEqual(ops, {"get-caller-identity", "list-schedules", "get-schedule"})

    def test_the_daily_schedule_alone_is_not_a_session(self):
        self.assertLive({"schedules": {f"{NAME}-daily": schedule("2026-11-29T21:05:00")}}, "false",
                        "NO_SESSION_ARMED")

    def test_a_hard_stop_in_the_past_or_too_far_ahead_is_not_live(self):
        for h, s in (("2026-11-29T09:30:00", "2026-11-29T10:00:00"),
                     ("2026-11-29T16:30:00", "2026-11-29T17:00:00")):
            with self.subTest(h=h):
                self.assertLive({"schedules": armed_pair(h, s)[0]}, "false", "NO_LIVE_SESSION_ARMED")

    def test_p_without_its_s_is_not_live(self):
        scheds, _, sn = armed_pair()
        del scheds[sn]
        self.assertLive({"schedules": scheds}, "false", "NO_LIVE_SESSION_ARMED")

    def test_any_difference_from_arm_is_not_live(self):
        variants = {
            "disabled": {"State": "DISABLED"},
            "dry run": {"Target": {"Arn": SM, "RoleArn": ROLE, "Input": json.dumps({"dryRun": True}),
                                   "RetryPolicy": {"MaximumRetryAttempts": 3}}},
            "other target": {"Target": {"Arn": SM + "x", "RoleArn": ROLE, "Input": json.dumps({"dryRun": False}),
                                        "RetryPolicy": {"MaximumRetryAttempts": 3}}},
            "flexible window": {"FlexibleTimeWindow": {"Mode": "FLEXIBLE"}},
            "kept after completion": {"ActionAfterCompletion": "NONE"},
            "other expression": {"ScheduleExpression": "at(2026-11-29T13:31:00)"},
        }
        for label, over in variants.items():
            with self.subTest(label=label):
                scheds, pn, _ = armed_pair()
                scheds[pn].update(over)
                self.assertLive({"schedules": scheds}, "false")

    def test_any_aws_error_is_not_live_and_still_exits_0(self):
        scheds, pn, _ = armed_pair()
        for fixture in ({"schedules": scheds, "caller_error": "AccessDenied"},
                        {"schedules": scheds, "account": "111111111111"},
                        {"schedules": scheds, "list_error": "AccessDeniedException"},
                        {"schedules": scheds, "list_malformed": True},
                        {"schedules": scheds, "get_errors": {pn: "ThrottlingException"}}):
            with self.subTest(fixture=sorted(k for k in fixture if k != "schedules")):
                self.assertLive(fixture, "false")

    def test_the_script_names_no_write_operation(self):
        with open(SCRIPT) as f:
            text = f.read()
        self.assertNotRegex(text, r"\b(create|delete|update|put|start|stop|tag)-[a-z-]+")
        self.assertNotIn("get-secret-value", text)


def job_block(text, job):
    m = re.search(rf"^  {job}:\n(.*?)(?=^  [a-z][a-z0-9_-]*:\n|\Z)", text, re.S | re.M)
    assert m, job
    return m.group(1)


class Workflow(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with open(WORKFLOW, encoding="utf-8") as f:
            cls.text = f.read()

    def test_the_live_job_runs_on_schedule_only_and_reads_with_the_session_deployer(self):
        body = job_block(self.text, "live")
        self.assertIn("if: github.event_name == 'schedule' && github.ref == 'refs/heads/main'", body)
        self.assertIn("environment: aws-nonprod-session", body)
        self.assertIn("live: ${{ steps.check.outputs.live }}", body)
        self.assertIn('"$GITHUB_WORKSPACE/scripts/aws/session-live-check.sh"', body)

    def test_both_down_jobs_skip_only_on_a_proven_live_session(self):
        for job in ("database", "session"):
            with self.subTest(job=job):
                body = job_block(self.text, job)
                self.assertIn("    needs: live\n", body)
                cond = re.search(r"^    if: >-\n((?:      .*\n)+)", body, re.M)
                self.assertTrue(cond, job)
                cond_text = " ".join(x.strip() for x in cond.group(1).splitlines())
                # A failed or skipped live job (every dispatched run) leaves the output empty: the job
                # still runs. Only an explicit live=true skips it.
                self.assertIn("!cancelled() && needs.live.outputs.live != 'true'", cond_text)
                self.assertNotIn("always()", cond_text)


if __name__ == "__main__":
    unittest.main()
