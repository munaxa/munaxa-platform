#!/usr/bin/env python3
"""Offline tests of scripts/aws/owner/work-product-credential.sh. No AWS call, no network.

Same harness as test_identity_sso_secrets.py (fake_aws.py and the two test-only substitutions).

    python3 scripts/aws/owner/test/test_work_product_credential.py
"""
import glob, json, os, shutil, subprocess, sys, unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import test_docs_testing_secrets as base  # noqa: E402
import test_identity_sso_secrets as sso  # noqa: E402

SCRIPT = os.path.join(HERE, "..", "work-product-credential.sh")
IDENTITY = "munaxa-nonprod/identity"
WORK = "munaxa-nonprod/work-api"
ID_PIN = "6619f4e2-acbd-4f97-b499-bb9aa0f306e1"
WORK_PIN = "54859853-5a73-45af-be2d-f84ccb3bfc29"


def work_bundle():
    return {"DATABASE_URL": f"postgresql://work_app:{sso.rnd()}@{base.HOST}:5432/work?sslmode=require",
            "PII_MATCH_SECRET": sso.rnd(), "CONTROL_PLANE_TOKEN": "mxc_" + sso.rnd(40)}


class Harness(base.Harness):
    def __init__(self):
        saved = base.SCRIPT
        base.SCRIPT = SCRIPT
        try:
            super().__init__()
        finally:
            base.SCRIPT = saved

    def seed(self, identity=None, work=None, id_version=ID_PIN, work_version=WORK_PIN):
        identity = identity or sso.stage_c()
        work = work or work_bundle()
        secrets = {}
        for name, b, v, suffix in ((IDENTITY, identity, id_version, "sn5umm"), (WORK, work, work_version, "wk1234")):
            secrets[name] = {"arn": f"arn:aws:secretsmanager:eu-central-1:229251310592:secret:{name}-{suffix}",
                             "kms": base.KMS, "versions": [{"id": v, "string": json.dumps(b), "stages": ["AWSCURRENT"]}]}
        json.dump({"account": "229251310592", "db_host": base.HOST, "secrets": secrets, "faults": {}}, open(self.state, "w"))
        if os.path.exists(self.state + ".ops"):
            os.remove(self.state + ".ops")
        return identity, work

    def run(self, *args, answers=()):
        with open(self.answers, "w") as f:
            f.write("\n".join(answers))
        before = set(glob.glob("/tmp/work-credential-cli-*"))
        env = {"PATH": "/usr/bin:/bin", "AWS_CONTAINER_CREDENTIALS_RELATIVE_URI": "/fake-credentials"}
        p = subprocess.run(["/bin/bash", "-p", self.script, *args], env=env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=120)
        assert not (set(glob.glob("/tmp/work-credential-cli-*")) - before), "CLI temporary home left behind"
        return p.returncode, p.stdout.decode()


class WorkProductCredentialTest(unittest.TestCase):
    def setUp(self):
        self.h = Harness()

    def tearDown(self):
        shutil.rmtree(self.h.dir, ignore_errors=True)

    def clean(self, out):
        for v in self.h.all_values():
            if len(v) >= 16:
                self.assertNotIn(v, out)
        self.assertFalse(any(o["leak"] for o in self.h.ops()), "a value reached a CLI argument or environment")
        self.assertNotIn("Traceback", out)

    def test_add_writes_the_same_credential_into_both_and_keeps_every_other_key(self):
        identity, work = self.h.seed()
        rc, out = self.h.run("add", answers=["ADD"])
        self.assertEqual(rc, 0, out)
        i, w = self.h.current(IDENTITY), self.h.current(WORK)
        cred = i["IDENTITY_PRODUCT_CREDENTIAL_WORK"]
        self.assertRegex(cred, r"^[A-Za-z0-9_-]{64}$")
        self.assertEqual(w["IDENTITY_PRODUCT_CREDENTIAL"], cred)
        self.assertEqual({k: v for k, v in i.items() if k != "IDENTITY_PRODUCT_CREDENTIAL_WORK"}, identity)
        self.assertEqual({k: v for k, v in w.items() if k != "IDENTITY_PRODUCT_CREDENTIAL"}, work)
        self.assertIn("ADDED VERIFIED", out)
        self.assertIn("version_id      identity ", out)
        self.clean(out)
        rc, out = self.h.run("status")
        self.assertEqual(rc, 0, out)
        self.assertIn("match           yes", out)
        self.clean(out)
        rc, out = self.h.run("add", answers=["ADD"])
        self.assertEqual(rc, 0, out)
        self.assertIn("ALREADY DONE", out)

    def test_not_confirmed_writes_nothing(self):
        self.h.seed()
        rc, out = self.h.run("add", answers=["no"])
        self.assertNotEqual(rc, 0)
        self.assertIn("NOT_CONFIRMED", out)
        self.assertFalse([o for o in self.h.ops() if o["op"] == "put-secret-value"])

    def test_refuses_an_unpinned_base(self):
        self.h.seed(work_version="11111111-2222-4333-8444-555555555555")
        rc, out = self.h.run("add", answers=["ADD"])
        self.assertNotEqual(rc, 0)
        self.assertIn("BASE_NOT_PINNED_VERSION munaxa-nonprod/work-api", out)
        self.assertFalse([o for o in self.h.ops() if o["op"] == "put-secret-value"])

    def test_usage(self):
        rc, out = self.h.run("add", "extra")
        self.assertEqual(rc, 2)
        self.assertIn("ABORT USAGE", out)


if __name__ == "__main__":
    unittest.main()
