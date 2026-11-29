#!/usr/bin/env python3
"""Offline tests of scripts/aws/owner/identity-sso-secrets.sh. No AWS call, no network.

Same harness as test_docs_testing_secrets.py (the fake CLI fake_aws.py, the two test-only
substitutions `AWS = find_cli()` and the body of `ask()`). The identity bundle is seeded the way
stage C left it (report 2026-11-13-identity-stage-c-cli): the five base keys and MFA_ENCRYPTION_KEYS.

    python3 scripts/aws/owner/test/test_identity_sso_secrets.py
"""
import base64, fcntl, glob, json, os, random, shutil, string, subprocess, sys, unittest, uuid, warnings

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import test_docs_testing_secrets as base  # noqa: E402

SCRIPT = os.path.join(HERE, "..", "identity-sso-secrets.sh")
BUNDLE = "munaxa-nonprod/identity"
HOST = base.HOST
MS = "FAKEVALUE8Q~abcdefghijklmnopqrstuvwxyz0123"          # Entra Value column shape, 40 characters
MS2 = "FAKEVALUE9Q~ZYXWVUTSRQPONMLKJIHGFEDCBA9876"
GOOGLE = "GOCSPX-FAKEVALUEabcdefghij_KLMNOP-qrs"
PINNED = "6619f4e2-acbd-4f97-b499-bb9aa0f306e1"         # nonprod.tfvars secret_version_ids.identity
SECRET_ID = "0f8fad5b-d9cb-469f-a165-70867728950e"         # what Entra shows as "Secret ID"
BASE_KEYS = ["DATABASE_URL", "IDENTITY_SIGNING_PRIVATE_KEY", "IDENTITY_SIGNING_SECRET", "REDIS_URL", "REDIS_PASSWORD",
             "MFA_ENCRYPTION_KEYS"]


def rnd(n=64):
    return "".join(random.SystemRandom().choice(string.ascii_letters + string.digits) for _ in range(n))


def stage_c(**override):
    pw = rnd()
    bundle = {
        "DATABASE_URL": f"postgresql://identity_app:{rnd()}@{HOST}:5432/identity?sslmode=require",
        "IDENTITY_SIGNING_PRIVATE_KEY": "-----BEGIN PRIVATE KEY-----\n" + rnd(180) + "\n-----END PRIVATE KEY-----\n",
        "IDENTITY_SIGNING_SECRET": rnd(),
        "REDIS_URL": f"redis://:{pw}@127.0.0.1:6379",
        "REDIS_PASSWORD": pw,  # the sidecar password, also inside REDIS_URL (Testing)
        "MFA_ENCRYPTION_KEYS": "mfa-nonprod-2026-11=" + base64.b64encode(os.urandom(32)).decode(),
    }
    bundle.update(override)
    return {k: v for k, v in bundle.items() if v is not None}


class IdentityHarness(base.Harness):
    def __init__(self):
        saved = base.SCRIPT
        base.SCRIPT = SCRIPT
        try:
            super().__init__()
        finally:
            base.SCRIPT = saved

    def reset(self, account="229251310592", bundle=None, version=PINNED):
        secrets = {BUNDLE: {"arn": f"arn:aws:secretsmanager:eu-central-1:229251310592:secret:{BUNDLE}-sn5umm",
                            "kms": base.KMS, "versions": []}}
        if bundle is not None:
            secrets[BUNDLE]["versions"].append({"id": version, "string": json.dumps(bundle), "stages": ["AWSCURRENT"]})
        json.dump({"account": account, "db_host": HOST, "secrets": secrets, "faults": {}}, open(self.state, "w"))
        if os.path.exists(self.state + ".ops"):
            os.remove(self.state + ".ops")

    def seed(self, **override):
        b = stage_c(**override)
        self.reset(bundle=b)
        return b

    def run(self, *args, answers=()):
        with open(self.answers, "w") as f:
            f.write("\n".join(answers))
        before = set(glob.glob("/tmp/identity-sso-cli-*"))
        env = {"PATH": "/usr/bin:/bin", "AWS_CONTAINER_CREDENTIALS_RELATIVE_URI": "/fake-credentials"}
        p = subprocess.run(["/bin/bash", "-p", self.script, *args], env=env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=120)
        left = set(glob.glob("/tmp/identity-sso-cli-*")) - before
        assert not left, "CLI temporary home left behind"
        return p.returncode, p.stdout.decode()


class IdentitySsoSecretsTest(unittest.TestCase):
    def setUp(self):
        self.h = IdentityHarness()

    def tearDown(self):
        shutil.rmtree(self.h.dir, ignore_errors=True)

    def assertClean(self, out):
        self.assertNotIn("FAKEVALUE", out)
        self.assertNotIn("GOCSPX-FAKE", out)
        for v in self.h.all_values():
            if len(v) >= 16:
                self.assertNotIn(v, out)
        self.assertFalse(any(o["leak"] for o in self.h.ops()), "a value reached a CLI argument or environment")
        self.assertNotIn("Traceback", out)

    def writes(self):
        return [o for o in self.h.ops() if o["op"] in ("put-secret-value", "create-secret", "delete-secret")]

    def add(self, key="IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", value=MS, word="ADD"):
        return self.h.run("add-key", key, answers=[word, value])

    def stages(self):
        return [v["stages"] for v in self.h.secrets()[BUNDLE]["versions"]]

    # ---- add-key ---------------------------------------------------------------------------------
    def test_add_microsoft_keeps_every_other_key(self):
        before = self.h.seed()
        rc, out = self.add()
        self.assertEqual(rc, 0, out)
        after = self.h.current(BUNDLE)
        self.assertEqual(sorted(after), sorted(BASE_KEYS + ["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"]))
        self.assertEqual(after["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"], MS)
        self.assertEqual({k: v for k, v in after.items() if k in BASE_KEYS}, before)
        self.assertEqual(self.stages(), [["AWSPREVIOUS"], ["AWSCURRENT"]])
        self.assertEqual([o["req_keys"] for o in self.writes()], [["ClientRequestToken", "SecretId", "SecretString"]])
        cur = [v["id"] for v in self.h.secrets()[BUNDLE]["versions"] if "AWSCURRENT" in v["stages"]][0]
        self.assertIn("ADDED VERIFIED", out)
        self.assertIn(f"version_id      identity {cur}", out)
        self.assertIn("changed_key     IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", out)
        self.assertClean(out)

    def test_both_providers_in_one_run(self):
        before = self.h.seed()
        rc, out = self.h.run("add-key", "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET",
                             answers=["ADD", MS, GOOGLE])
        self.assertEqual(rc, 0, out)
        after = self.h.current(BUNDLE)
        self.assertEqual(after["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"], MS)
        self.assertEqual(after["IDENTITY_SSO_GOOGLE_CLIENT_SECRET"], GOOGLE)
        self.assertEqual({k: v for k, v in after.items() if k in BASE_KEYS}, before)
        self.assertEqual(len(self.writes()), 1)
        self.assertIn("changed_key     IDENTITY_SSO_MICROSOFT_CLIENT_SECRET IDENTITY_SSO_GOOGLE_CLIENT_SECRET", out)
        self.assertClean(out)

    def test_both_providers_with_a_bad_second_value_writes_nothing(self):
        self.h.seed()
        for answers, reason in ((["ADD", MS, MS], "GOOGLE_SECRET_FORMAT"), (["ADD", MS], "NO_TERMINAL")):
            rc, out = self.h.run("add-key", "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET",
                                 answers=answers)
            self.assertEqual(rc, 1)
            self.assertIn(f"ABORT {reason}", out)
            self.assertClean(out)
        self.assertEqual(self.writes(), [])

    def test_second_write_needs_the_pin_moved_first(self):
        # After a write, AWSCURRENT is no longer the pinned version: a second write is refused until
        # the Testing pin (and EXPECTED_BASE) name the new version.
        self.h.seed()
        self.assertEqual(self.add()[0], 0)
        rc, out = self.add("IDENTITY_SSO_GOOGLE_CLIENT_SECRET", GOOGLE)
        self.assertEqual(rc, 1)
        self.assertIn("ABORT BASE_NOT_PINNED_VERSION", out)
        self.assertEqual(len(self.writes()), 1)
        self.assertClean(out)

    def test_google_added_to_a_bundle_with_microsoft_keeps_both(self):
        self.h.seed(IDENTITY_SSO_MICROSOFT_CLIENT_SECRET=MS)
        rc, out = self.add("IDENTITY_SSO_GOOGLE_CLIENT_SECRET", GOOGLE)
        self.assertEqual(rc, 0, out)
        after = self.h.current(BUNDLE)
        self.assertEqual(after["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"], MS)
        self.assertEqual(after["IDENTITY_SSO_GOOGLE_CLIENT_SECRET"], GOOGLE)
        self.assertIn("sso_keys        IDENTITY_SSO_GOOGLE_CLIENT_SECRET IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", out)
        self.assertEqual(self.stages(), [["AWSPREVIOUS"], ["AWSCURRENT"]])
        self.assertClean(out)

    def test_replace_keeps_the_resend_key_byte_for_byte(self):
        resend = "re_FAKEVALUE_resend_Abcdefghijklmnop12"
        before = self.h.seed(IDENTITY_SSO_MICROSOFT_CLIENT_SECRET=MS, IDENTITY_EMAIL_RESEND_API_KEY=resend)
        rc, out = self.h.run("replace-key", "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", answers=["REPLACE", MS2])
        self.assertEqual(rc, 0, out)
        after = self.h.current(BUNDLE)
        self.assertEqual(after["IDENTITY_EMAIL_RESEND_API_KEY"], resend)
        self.assertEqual({k: v for k, v in after.items() if k != "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"},
                         {k: v for k, v in before.items() if k != "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"})
        self.assertClean(out)

    def test_malformed_resend_key_in_the_bundle_is_refused(self):
        self.h.seed(IDENTITY_EMAIL_RESEND_API_KEY="pending-resend-key-" + "x" * 32)
        rc, out = self.add()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT CURRENT_BUNDLE_NOT_AS_EXPECTED IDENTITY_EMAIL_RESEND_API_KEY", out)
        self.assertEqual(self.writes(), [])

    def test_add_when_present_is_refused(self):
        self.h.seed(IDENTITY_SSO_MICROSOFT_CLIENT_SECRET=MS)
        rc, out = self.add(value=MS2)
        self.assertEqual(rc, 1)
        self.assertIn("ABORT KEY_ALREADY_PRESENT", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_secret_id_instead_of_value_is_refused(self):
        self.h.seed()
        rc, out = self.add(value=SECRET_ID)
        self.assertEqual(rc, 1)
        self.assertIn("ABORT LOOKS_LIKE_SECRET_ID", out)
        self.assertNotIn(SECRET_ID, out)
        self.assertEqual(self.writes(), [])

    def test_malformed_or_empty_values_are_refused(self):
        self.h.seed()
        for key, bad, reason in (("IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", "", "MICROSOFT_SECRET_FORMAT"),
                                 ("IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", "FAKEVALUE short", "MICROSOFT_SECRET_FORMAT"),
                                 ("IDENTITY_SSO_GOOGLE_CLIENT_SECRET", MS, "GOOGLE_SECRET_FORMAT"),
                                 ("IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", GOOGLE, "LOOKS_LIKE_GOOGLE_SECRET"),
                                 ("IDENTITY_SSO_GOOGLE_CLIENT_SECRET", "GOCSPX-x", "GOOGLE_SECRET_FORMAT")):
            rc, out = self.add(key, bad)
            self.assertEqual(rc, 1, (key, bad))
            self.assertIn(f"ABORT {reason}", out)
            self.assertNotIn("FAKEVALUE", out)
        self.assertEqual(self.writes(), [])

    def test_value_reusing_another_secret_is_refused(self):
        signing = "FAKEVALUEsigning" + rnd(32)
        self.h.seed(IDENTITY_SIGNING_SECRET=signing)
        rc, out = self.add(value=signing)
        self.assertEqual(rc, 1)
        self.assertIn("ABORT VALUE_REUSES_ANOTHER_SECRET", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_not_confirmed_reads_and_writes_nothing(self):
        self.h.seed()
        rc, out = self.add(word="add")
        self.assertEqual(rc, 1)
        self.assertIn("ABORT NOT_CONFIRMED", out)
        self.assertEqual(self.writes(), [])
        self.assertEqual([o for o in self.h.ops() if o["op"] == "get-secret-value"], [])

    def test_base_other_than_the_pinned_version_is_refused(self):
        self.h.reset(bundle=stage_c(), version=str(uuid.uuid4()))
        rc, out = self.add()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT BASE_NOT_PINNED_VERSION", out)
        self.assertEqual(self.writes(), [])
        self.assertEqual([o for o in self.h.ops() if o["op"] == "get-secret-value"], [])

    # ---- replace-key -----------------------------------------------------------------------------
    def test_replace_changes_only_that_key(self):
        before = self.h.seed(IDENTITY_SSO_MICROSOFT_CLIENT_SECRET=MS, IDENTITY_SSO_GOOGLE_CLIENT_SECRET=GOOGLE)
        rc, out = self.h.run("replace-key", "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", answers=["REPLACE", MS2])
        self.assertEqual(rc, 0, out)
        after = self.h.current(BUNDLE)
        self.assertEqual(after["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"], MS2)
        self.assertEqual({k: v for k, v in after.items() if k != "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"},
                         {k: v for k, v in before.items() if k != "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"})
        self.assertIn("REPLACED VERIFIED", out)
        self.assertClean(out)

    def test_replace_missing_or_same_is_refused(self):
        self.h.seed()
        rc, out = self.h.run("replace-key", "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", answers=["REPLACE", MS])
        self.assertEqual(rc, 1)
        self.assertIn("ABORT KEY_NOT_PRESENT", out)
        self.h.seed(IDENTITY_SSO_MICROSOFT_CLIENT_SECRET=MS)
        rc, out = self.h.run("replace-key", "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", answers=["REPLACE", MS])
        self.assertEqual(rc, 1)
        self.assertIn("ABORT SAME_VALUE", out)
        self.assertEqual(self.writes(), [])

    # ---- the current bundle ----------------------------------------------------------------------
    def test_unexpected_current_bundle_is_refused(self):
        for override in ({"MFA_ENCRYPTION_KEYS": None}, {"EXTRA": "x" * 20}, {"REDIS_URL": "http://x"},
                         {"REDIS_PASSWORD": ""}, {"IDENTITY_SSO_GOOGLE_CLIENT_SECRET": "not-google-0123456789"}):
            self.h.seed(**override)
            rc, out = self.add()
            self.assertEqual(rc, 1, override)
            self.assertRegex(out, r"ABORT (CURRENT_BUNDLE_NOT_AS_EXPECTED|KEYS_UNEXPECTED)")
            self.assertEqual(self.writes(), [])
            self.assertClean(out)

    def test_empty_bundle_is_refused(self):
        self.h.reset(bundle=None)
        rc, out = self.add()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT BUNDLE_EMPTY", out)
        self.assertEqual(self.writes(), [])

    def test_wrong_account_stops_before_any_secret_call(self):
        self.h.reset(account="111111111111", bundle=stage_c())
        rc, out = self.add()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT WRONG_ACCOUNT", out)
        self.assertFalse([o for o in self.h.ops() if "secret" in o["op"]])

    # ---- status, usage, process hygiene ----------------------------------------------------------
    def test_status_prints_key_names_only(self):
        self.h.seed()
        rc, out = self.h.run("status")
        self.assertEqual(rc, 0, out)
        self.assertIn("sso_keys        none", out)
        self.assertIn("bundle_check    ok", out)
        self.assertEqual(self.writes(), [])
        self.assertEqual(self.add()[0], 0)
        rc, out = self.h.run("status")
        self.assertIn("sso_keys        IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", out)
        self.assertClean(out)

    def test_other_modes_and_keys_are_refused(self):
        for args in (["add-key", "DATABASE_URL"], ["add-key", "MFA_ENCRYPTION_KEYS"], ["add-key"],
                     ["add-key", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET", "x"], ["replace-key", "REDIS_URL"],
                     ["add-key", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET"],
                     ["replace-key", "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET"],
                     ["add-key", "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET", "x"],
                     ["status", "x"], ["delete"], []):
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
        self.assertEqual(self.add()[0], 0)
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
        fd = os.open("/tmp/identity-sso-secrets.lock", os.O_RDWR | os.O_CREAT, 0o600)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            rc, out = self.add()
        finally:
            os.close(fd)
        self.assertEqual(rc, 1)
        self.assertIn("ABORT ANOTHER_RUN_IN_PROGRESS", out)
        self.assertEqual(self.h.ops(), [])

    def test_lost_write_response_is_reported_as_after_write(self):
        self.h.seed()
        s = json.load(open(self.h.state))
        s["put_store_then_fail_at"] = {"nth": 1}
        json.dump(s, open(self.h.state, "w"))
        rc, out = self.add()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT AFTER_WRITE_ATTEMPT", out)
        self.assertClean(out)


if __name__ == "__main__":
    warnings.simplefilter("ignore", ResourceWarning)
    unittest.main(verbosity=2)
