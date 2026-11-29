#!/usr/bin/env python3
"""Offline tests of scripts/aws/owner/school-testing-secrets.sh. No AWS call, no network.

Same harness as test_docs_testing_secrets.py (the fake CLI fake_aws.py, the two test-only
substitutions `AWS = find_cli()` and the body of `ask()`). The School bundles are seeded the way
they were generated inside AWS on 26 Nov (report 2026-11-26-school-testing): GetRandomPassword
values (64 letters and digits), a marked CONTROL_PLANE_TOKEN placeholder and an empty RESEND_API_KEY.

    python3 scripts/aws/owner/test/test_school_testing_secrets.py
"""
import fcntl, glob, json, os, random, shutil, string, subprocess, sys, unittest, uuid, warnings

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import test_docs_testing_secrets as base  # noqa: E402

SCRIPT = os.path.join(HERE, "..", "school-testing-secrets.sh")
API, MIG = "munaxa-nonprod/school-api", "munaxa-nonprod/school-migrate"
HOST = base.HOST
CONTROL = "mxc_0b6f7c1e-2f43-4e7a-9d0c-1a2b3c4d5e6f_FAKEVALUEcontrolSecret0123456789abcdefABCD"
CONTROL2 = "mxc_1c7a8d2f-3a54-4f8b-8e1d-2b3c4d5e6f70_FAKEVALUEsecondSecret0123456789abcdefABCD"
API_KEYS = ["DATABASE_URL", "JWT_ACCESS_SECRET", "JWT_REFRESH_SECRET", "CONTROL_PLANE_TOKEN", "RESEND_API_KEY",
            "IDENTITY_SIGN_IN_CLIENT_SECRETS"]


def rnd():
    return "".join(random.SystemRandom().choice(string.ascii_letters + string.digits) for _ in range(64))


def generated(**override):
    """The bundles as the 26 Nov generation wrote them."""
    api = {
        "DATABASE_URL": f"postgresql://munaxa_app:{rnd()}@{HOST}:5432/school?sslmode=require",
        "JWT_ACCESS_SECRET": rnd(),
        "JWT_REFRESH_SECRET": rnd(),
        "CONTROL_PLANE_TOKEN": "pending-control-credential-" + rnd(),
        "RESEND_API_KEY": "",
        "IDENTITY_SIGN_IN_CLIENT_SECRETS": "school-munaxa-demo=" + rnd(),
    }
    api.update(override)
    mig = {"DATABASE_MIGRATION_URL": f"postgresql://school_owner:{rnd()}@{HOST}:5432/school?sslmode=require"}
    return api, mig


class SchoolHarness(base.Harness):
    def __init__(self):
        saved = base.SCRIPT
        base.SCRIPT = SCRIPT
        try:
            super().__init__()
        finally:
            base.SCRIPT = saved

    def reset(self, account="229251310592", api=None, mig=None):
        secrets = {n: {"arn": f"arn:aws:secretsmanager:eu-central-1:229251310592:secret:{n}-{s}", "kms": base.KMS, "versions": []}
                   for n, s in ((API, "Sc12Ab"), (MIG, "Sc34Cd"))}
        for name, value in ((API, api), (MIG, mig)):
            if value is not None:
                secrets[name]["versions"].append({"id": str(uuid.uuid4()), "string": json.dumps(value), "stages": ["AWSCURRENT"]})
        json.dump({"account": account, "db_host": HOST, "secrets": secrets, "faults": {}}, open(self.state, "w"))
        if os.path.exists(self.state + ".ops"):
            os.remove(self.state + ".ops")

    def seed(self, **override):
        api, mig = generated(**override)
        self.reset(api=api, mig=mig)
        return api

    def run(self, *args, answers=()):
        with open(self.answers, "w") as f:
            f.write("\n".join(answers))
        before = set(glob.glob("/tmp/school-secrets-cli-*"))
        env = {"PATH": "/usr/bin:/bin", "AWS_CONTAINER_CREDENTIALS_RELATIVE_URI": "/fake-credentials"}
        p = subprocess.run(["/bin/bash", "-p", self.script, *args], env=env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=120)
        left = set(glob.glob("/tmp/school-secrets-cli-*")) - before
        assert not left, "CLI temporary home left behind"
        return p.returncode, p.stdout.decode()


class SchoolTestingSecretsTest(unittest.TestCase):
    def setUp(self):
        self.h = SchoolHarness()

    def tearDown(self):
        shutil.rmtree(self.h.dir, ignore_errors=True)

    def assertClean(self, out):
        self.assertNotIn("FAKEVALUE", out)
        for v in self.h.all_values():
            if len(v) >= 16:
                self.assertNotIn(v, out)
        self.assertFalse(any(o["leak"] for o in self.h.ops()), "a value reached a CLI argument or environment")
        self.assertNotIn("Traceback", out)

    def writes(self):
        return [o for o in self.h.ops() if o["op"] in ("put-secret-value", "create-secret", "delete-secret")]

    def replace(self, token=CONTROL, word="REPLACE"):
        return self.h.run("replace-key", "CONTROL_PLANE_TOKEN", answers=[word, token])

    # ---- replace-key ---------------------------------------------------------------------------
    def test_replace_placeholder_changes_only_that_key(self):
        before = self.h.seed()
        rc, out = self.replace()
        self.assertEqual(rc, 0, out)
        after = self.h.current(API)
        self.assertEqual(sorted(after), sorted(API_KEYS))
        self.assertEqual(after["CONTROL_PLANE_TOKEN"], CONTROL)
        self.assertEqual({k: v for k, v in after.items() if k != "CONTROL_PLANE_TOKEN"},
                         {k: v for k, v in before.items() if k != "CONTROL_PLANE_TOKEN"})
        self.assertEqual(after["RESEND_API_KEY"], "")
        self.assertEqual([v["stages"] for v in self.h.secrets()[API]["versions"]], [["AWSPREVIOUS"], ["AWSCURRENT"]])
        self.assertEqual(len(self.h.secrets()[MIG]["versions"]), 1)
        self.assertEqual([o["req_keys"] for o in self.writes()], [["ClientRequestToken", "SecretId", "SecretString"]])
        self.assertIn("REPLACED VERIFIED", out)
        cur = [v["id"] for v in self.h.secrets()[API]["versions"] if "AWSCURRENT" in v["stages"]][0]
        self.assertIn(f"version_id      school-api {cur}", out)
        self.assertIn("changed_key     CONTROL_PLANE_TOKEN", out)
        self.assertClean(out)

    def test_second_replace_moves_awsprevious(self):
        self.h.seed()
        self.assertEqual(self.replace()[0], 0)
        rc, out = self.replace(CONTROL2)
        self.assertEqual(rc, 0, out)
        self.assertEqual([v["stages"] for v in self.h.secrets()[API]["versions"]], [[], ["AWSPREVIOUS"], ["AWSCURRENT"]])
        self.assertEqual(self.h.current(API)["CONTROL_PLANE_TOKEN"], CONTROL2)
        self.assertClean(out)

    def test_replace_with_the_same_token_writes_nothing(self):
        self.h.seed(CONTROL_PLANE_TOKEN=CONTROL)
        rc, out = self.replace()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT SAME_VALUE", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_replace_with_a_malformed_or_empty_token_writes_nothing(self):
        self.h.seed()
        for bad in ("FAKEVALUE-not-mxc-0123456789abcdef0123", ""):
            rc, out = self.replace(bad)
            self.assertEqual(rc, 1)
            self.assertIn("ABORT CONTROL_TOKEN_FORMAT", out)
            self.assertNotIn("FAKEVALUE", out)
        self.assertEqual(self.writes(), [])

    def test_replace_not_confirmed_writes_nothing(self):
        self.h.seed()
        rc, out = self.replace(word="replace")
        self.assertEqual(rc, 1)
        self.assertIn("ABORT NOT_CONFIRMED", out)
        self.assertEqual(self.writes(), [])
        self.assertEqual([o for o in self.h.ops() if o["op"] == "get-secret-value"], [])

    def test_replace_before_fill_is_refused(self):
        rc, out = self.replace()
        self.assertEqual(rc, 1)
        self.assertIn("BUNDLES_NOT_FILLED", out)
        self.assertEqual(self.writes(), [])

    def test_unexpected_current_bundle_is_refused(self):
        for override in ({"DATABASE_URL": f"postgresql://school_owner:{rnd()}@{HOST}:5432/school?sslmode=require"},
                         {"IDENTITY_SIGN_IN_CLIENT_SECRETS": "other-client=" + rnd()},
                         {"JWT_ACCESS_SECRET": ""}, {"JWT_REFRESH_SECRET": "short"}):
            self.h.seed(**override)
            rc, out = self.replace()
            self.assertEqual(rc, 1, override)
            # An empty value stops already at the read (KEYS_UNEXPECTED), the rest at the shape check.
            self.assertRegex(out, r"ABORT (CURRENT_API_BUNDLE_NOT_AS_EXPECTED|KEYS_UNEXPECTED)")
            self.assertEqual(self.writes(), [])
            self.assertClean(out)

    def test_bundle_with_an_extra_or_missing_key_is_refused(self):
        api, mig = generated()
        api["EXTRA"] = "x"
        self.h.reset(api=api, mig=mig)
        rc, out = self.replace()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT KEYS_UNEXPECTED", out)
        api, mig = generated()
        del api["RESEND_API_KEY"]
        self.h.reset(api=api, mig=mig)
        rc, out = self.replace()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT KEYS_UNEXPECTED", out)
        self.assertEqual(self.writes(), [])

    def test_wrong_account_stops_before_any_secret_call(self):
        api, mig = generated()
        self.h.reset(account="111111111111", api=api, mig=mig)
        rc, out = self.replace()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT WRONG_ACCOUNT", out)
        self.assertFalse([o for o in self.h.ops() if o["op"].endswith("secret") or "secret" in o["op"]])

    # ---- status, usage, process hygiene ----------------------------------------------------------
    def test_status_prints_no_value(self):
        self.h.seed()
        rc, out = self.h.run("status")
        self.assertEqual(rc, 0, out)
        self.assertIn("STATUS OK", out)
        self.assertIn("control_token   placeholder", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_status_after_replace_reports_mxc(self):
        self.h.seed()
        self.assertEqual(self.replace()[0], 0)
        rc, out = self.h.run("status")
        self.assertEqual(rc, 0, out)
        self.assertIn("control_token   mxc", out)
        self.assertClean(out)

    def test_other_modes_and_keys_are_refused(self):
        for args in (["replace-key", "JWT_ACCESS_SECRET"], ["replace-key", "DATABASE_URL"], ["replace-key"],
                     ["replace-key", "CONTROL_PLANE_TOKEN", "extra"], ["bundles"], ["status", "x"], []):
            rc, out = self.h.run(*args)
            self.assertEqual(rc, 2, args)
            self.assertIn("ABORT USAGE", out)
        self.assertEqual(self.h.ops(), [])

    def test_sourcing_is_refused(self):
        p = subprocess.run(["/bin/bash", "-c", f"source {self.h.script} status; echo rc=$?"],
                           env={"PATH": "/usr/bin:/bin"}, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        out = p.stdout.decode()
        self.assertIn("ABORT SOURCED", out)
        self.assertIn("rc=1", out)
        self.assertEqual(self.h.ops(), [])

    def test_missing_cloudshell_credentials_stops_before_any_aws_call(self):
        with open(self.h.answers, "w") as f:
            f.write("")
        p = subprocess.run(["/bin/bash", "-p", self.h.script, "status"], env={"PATH": "/usr/bin:/bin"},
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        self.assertEqual(p.returncode, 1)
        self.assertIn("ABORT CLOUDSHELL_CREDENTIALS_MISSING", p.stdout.decode())
        self.assertEqual(self.h.ops(), [])

    def test_cli_runs_with_an_allowlisted_environment(self):
        self.h.seed()
        self.assertEqual(self.replace()[0], 0)
        names = set()
        for o in self.h.ops():
            names.update(o["env_names"])
        allowed = {"PATH", "HOME", "LANG", "LC_ALL", "AWS_CONFIG_FILE", "AWS_SHARED_CREDENTIALS_FILE", "AWS_REGION",
                   "AWS_DEFAULT_REGION", "AWS_PAGER", "AWS_CLI_AUTO_PROMPT", "AWS_RETRY_MODE", "AWS_MAX_ATTEMPTS",
                   "AWS_EC2_METADATA_DISABLED", "AWS_CLI_FILE_ENCODING", "AWS_CONTAINER_CREDENTIALS_RELATIVE_URI",
                   "PWD", "SHLVL", "_"}
        self.assertLessEqual(names, allowed, names - allowed)

    def test_second_run_while_one_holds_the_lock_stops_before_any_aws_call(self):
        self.h.seed()
        fd = os.open("/tmp/school-testing-secrets.lock", os.O_RDWR | os.O_CREAT, 0o600)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            rc, out = self.replace()
        finally:
            os.close(fd)
        self.assertEqual(rc, 1)
        self.assertIn("ABORT ANOTHER_RUN_IN_PROGRESS", out)
        self.assertEqual(self.h.ops(), [])

    def test_shell_tracing_does_not_print_the_container_token(self):
        self.h.seed()
        with open(self.h.answers, "w") as f:
            f.write("")
        env = {"PATH": "/usr/bin:/bin", "AWS_CONTAINER_CREDENTIALS_FULL_URI": "http://127.0.0.1:1338/fake",
               "AWS_CONTAINER_AUTHORIZATION_TOKEN": "FAKEVALUE-container-token-0123456789"}
        p = subprocess.run(["/bin/bash", "-x", self.h.script, "status"], env=env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=120)
        out = p.stdout.decode()
        self.assertEqual(p.returncode, 0, out)
        self.assertNotIn("FAKEVALUE", out)


if __name__ == "__main__":
    warnings.simplefilter("ignore", ResourceWarning)
    unittest.main(verbosity=2)
