#!/usr/bin/env python3
"""Offline tests of scripts/aws/owner/school-fcm-secret.sh. No AWS call, no network.

Same harness as test_identity_resend_secret.py (the fake CLI fake_aws.py and the two test-only
substitutions). The school-api bundle is seeded at the Testing pin's version id (0deb44c4) with the
base keys only (RESEND_API_KEY empty, as in Testing), so add-key runs. The key file is a fake service account key in the home
directory.

    python3 scripts/aws/owner/test/test_school_fcm_secret.py
"""
import fcntl, glob, json, os, shutil, subprocess, sys, tempfile, unittest, warnings

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import test_docs_testing_secrets as base  # noqa: E402
import test_identity_sso_secrets as sso  # noqa: E402

SCRIPT = os.path.join(HERE, "..", "school-fcm-secret.sh")
BUNDLE = "munaxa-nonprod/school-api"
BASE = "0deb44c4-4ee6-401b-96a6-37d9d7287301"
KEY = "FCM_SERVICE_ACCOUNT_JSON"
# Built from parts so secret scanners do not take the fake key for a real one.
PEM = "-----BEGIN " + "PRIVATE KEY-----\nFAKEVALUE\n-----END " + "PRIVATE KEY-----\n"


def service_account(email="munaxa-school-push@munaxa-school.iam.gserviceaccount.com", **override):
    k = {"type": "service_account", "project_id": "munaxa-school", "private_key_id": "FAKEVALUEabc123",
         "private_key": PEM, "client_email": email, "client_id": "123456789012345678901",
         "token_uri": "https://oauth2.googleapis.com/token"}
    k.update(override)
    return k


def school_bundle(**override):
    b = {"DATABASE_URL": f"postgresql://school_app:{sso.rnd()}@{base.HOST}:5432/school?sslmode=require",
         "JWT_ACCESS_SECRET": sso.rnd(), "JWT_REFRESH_SECRET": sso.rnd(),
         "CONTROL_PLANE_TOKEN": "pending-control-credential-" + sso.rnd(16),
         "RESEND_API_KEY": "", "IDENTITY_SIGN_IN_CLIENT_SECRETS": "school-munaxa-demo=" + sso.rnd()}
    b.update(override)
    return b


class FcmHarness(base.Harness):
    def __init__(self):
        saved = base.SCRIPT
        base.SCRIPT = SCRIPT
        try:
            super().__init__()
        finally:
            base.SCRIPT = saved
        # The script takes a key file only from a home directory (/home/..., as in CloudShell).
        home = os.environ.get("SCHOOL_FCM_TEST_HOME") or os.path.expanduser("~")
        self.home = tempfile.mkdtemp(prefix="school-fcm-test-", dir=home)

    def reset(self, account="229251310592", bundle=None, version=BASE):
        secrets = {BUNDLE: {"arn": f"arn:aws:secretsmanager:eu-central-1:229251310592:secret:{BUNDLE}-a1B2c3",
                            "kms": base.KMS, "versions": []}}
        if bundle is not None:
            secrets[BUNDLE]["versions"].append({"id": version, "string": json.dumps(bundle), "stages": ["AWSCURRENT"]})
        json.dump({"account": account, "db_host": base.HOST, "secrets": secrets, "faults": {}}, open(self.state, "w"))
        if os.path.exists(self.state + ".ops"):
            os.remove(self.state + ".ops")

    def key_file(self, content):
        path = os.path.join(self.home, "munaxa-school-key.json")
        with open(path, "w") as f:
            f.write(content if isinstance(content, str) else json.dumps(content, indent=2))
        return path

    def run(self, *args, answers=()):
        with open(self.answers, "w") as f:
            f.write("\n".join(answers))
        before = set(glob.glob("/tmp/school-fcm-cli-*"))
        env = {"PATH": "/usr/bin:/bin", "AWS_CONTAINER_CREDENTIALS_RELATIVE_URI": "/fake-credentials"}
        p = subprocess.run(["/bin/bash", "-p", self.script, *args], env=env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=120)
        left = set(glob.glob("/tmp/school-fcm-cli-*")) - before
        assert not left, "CLI temporary home left behind"
        return p.returncode, p.stdout.decode()


class SchoolFcmSecretTest(unittest.TestCase):
    def setUp(self):
        self.h = FcmHarness()

    def tearDown(self):
        shutil.rmtree(self.h.dir, ignore_errors=True)
        shutil.rmtree(self.h.home, ignore_errors=True)

    def assertClean(self, out):
        self.assertNotIn("FAKEVALUE", out)
        self.assertNotIn("PRIVATE KEY", out)
        for v in self.h.all_values():
            if len(v) >= 16:
                self.assertNotIn(v, out)
        self.assertFalse(any(o["leak"] for o in self.h.ops()), "a value reached a CLI argument or environment")
        self.assertNotIn("Traceback", out)

    def writes(self):
        return [o for o in self.h.ops() if o["op"] in ("put-secret-value", "create-secret", "delete-secret",
                                                         "update-secret", "update-secret-version-stage")]

    def test_add_stores_the_compact_key_keeps_every_other_key_and_deletes_the_file(self):
        before = school_bundle()
        self.h.reset(bundle=before)
        path = self.h.key_file(service_account())
        rc, out = self.h.run("add-key", path, answers=["ADD"])
        self.assertEqual(rc, 0, out)
        after = self.h.current(BUNDLE)
        self.assertEqual(json.loads(after[KEY]), service_account())
        self.assertNotIn("\n  ", after[KEY])
        self.assertEqual({k: v for k, v in after.items() if k != KEY}, before)
        self.assertEqual(len(self.writes()), 1)
        self.assertFalse(os.path.exists(path))
        cur = [v["id"] for v in self.h.secrets()[BUNDLE]["versions"] if "AWSCURRENT" in v["stages"]][0]
        self.assertIn("ADDED VERIFIED", out)
        self.assertIn(f"version_id      school-api {cur}   (AWSCURRENT; {BASE} is AWSPREVIOUS)", out)
        self.assertIn("key_file        overwritten and deleted", out)
        self.assertClean(out)

    def test_the_default_firebase_admin_account_is_refused(self):
        self.h.reset(bundle=school_bundle())
        path = self.h.key_file(service_account("firebase-adminsdk-abc12@munaxa-school.iam.gserviceaccount.com"))
        rc, out = self.h.run("add-key", path, answers=["ADD"])
        self.assertEqual(rc, 1)
        self.assertIn("ABORT DEFAULT_FIREBASE_ADMIN_ACCOUNT", out)
        self.assertIn("KEY_FILE_STILL_IN_HOME delete it now with: rm ", out)
        self.assertTrue(os.path.exists(path))
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_not_a_key_is_refused_before_any_secret_read(self):
        self.h.reset(bundle=school_bundle())
        for bad, reason in (("not json", "KEY_FILE_NOT_JSON"),
                            (service_account(type="authorized_user"), "NOT_A_SERVICE_ACCOUNT_KEY"),
                            (service_account(private_key="abc"), "PRIVATE_KEY_FORMAT")):
            rc, out = self.h.run("add-key", self.h.key_file(bad), answers=["ADD"])
            self.assertEqual(rc, 1, reason)
            self.assertIn(f"ABORT {reason}", out)
        self.assertEqual([o for o in self.h.ops() if o["op"] == "get-secret-value"], [])
        self.assertEqual(self.writes(), [])

    def test_a_file_outside_the_home_directory_is_refused(self):
        self.h.reset(bundle=school_bundle())
        path = os.path.join(self.h.dir, "key.json")
        with open(path, "w") as f:
            json.dump(service_account(), f)
        rc, out = self.h.run("add-key", path, answers=["ADD"])
        self.assertEqual(rc, 1)
        self.assertIn("ABORT KEY_FILE_NOT_IN_HOME", out)
        self.assertEqual(self.writes(), [])

    def test_add_when_present_is_refused_and_replace_changes_only_that_key(self):
        old = json.dumps(service_account(private_key_id="FAKEVALUEold"), separators=(",", ":"))
        before = school_bundle(**{KEY: old})
        self.h.reset(bundle=before)
        rc, out = self.h.run("add-key", self.h.key_file(service_account()), answers=["ADD"])
        self.assertEqual(rc, 1)
        self.assertIn("ABORT KEY_ALREADY_PRESENT", out)
        rc, out = self.h.run("replace-key", self.h.key_file(service_account()), answers=["REPLACE"])
        self.assertEqual(rc, 0, out)
        after = self.h.current(BUNDLE)
        self.assertEqual(json.loads(after[KEY]), service_account())
        self.assertEqual({k: v for k, v in after.items() if k != KEY}, {k: v for k, v in before.items() if k != KEY})
        self.assertClean(out)

    def test_base_other_than_the_pinned_version_is_refused(self):
        self.h.reset(bundle=school_bundle(), version="7e14f855-452c-44b1-98e1-78c5c8b77d50")
        rc, out = self.h.run("add-key", self.h.key_file(service_account()), answers=["ADD"])
        self.assertEqual(rc, 1)
        self.assertIn("ABORT BASE_NOT_PINNED_VERSION", out)
        self.assertEqual(self.writes(), [])

    def test_not_confirmed_reads_and_writes_nothing(self):
        self.h.reset(bundle=school_bundle())
        rc, out = self.h.run("add-key", self.h.key_file(service_account()), answers=["add"])
        self.assertEqual(rc, 1)
        self.assertIn("ABORT NOT_CONFIRMED", out)
        self.assertEqual([o for o in self.h.ops() if o["op"] == "get-secret-value"], [])
        self.assertEqual(self.writes(), [])

    def test_status_prints_key_names_only(self):
        self.h.reset(bundle=school_bundle(**{KEY: json.dumps(service_account(), separators=(",", ":"))}))
        rc, out = self.h.run("status")
        self.assertEqual(rc, 0, out)
        self.assertIn(f"optional_keys   {KEY}", out)
        self.assertIn("bundle_check    ok", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_a_key_of_the_work_firebase_project_is_refused(self):
        self.h.reset(bundle=school_bundle())
        work = service_account("munaxa-school-push@munaxa-work.iam.gserviceaccount.com", project_id="munaxa-work")
        rc, out = self.h.run("add-key", self.h.key_file(work))
        self.assertNotEqual(rc, 0)
        self.assertIn("ABORT NOT_THE_SCHOOL_FIREBASE_PROJECT", out)
        self.assertEqual(self.writes(), [])

    def test_only_the_mail_key_may_be_empty(self):
        # RESEND_API_KEY is empty in Testing (School skips mail); any other empty value is refused.
        self.h.reset(bundle=school_bundle(JWT_ACCESS_SECRET=""))
        rc, out = self.h.run("status")
        self.assertNotIn("bundle_check    ok", out)
        self.assertEqual(self.writes(), [])

    def test_other_modes_and_arguments_are_refused(self):
        self.h.reset(bundle=school_bundle())
        for args in ((), ("add-key",), ("status", "x"), ("delete",), ("add-key", "/nonexistent/key.json")):
            rc, out = self.h.run(*args)
            self.assertEqual(rc, 2, args)
            self.assertIn("ABORT", out)
        self.assertEqual(self.h.ops(), [])

    def test_wrong_account_stops_before_any_secret_call(self):
        self.h.reset(account="111111111111", bundle=school_bundle())
        rc, out = self.h.run("add-key", self.h.key_file(service_account()), answers=["ADD"])
        self.assertEqual(rc, 1)
        self.assertIn("ABORT WRONG_ACCOUNT", out)
        self.assertEqual([o for o in self.h.ops() if o["service"] == "secretsmanager"], [])

    def test_second_run_while_one_holds_the_lock_stops_before_any_aws_call(self):
        self.h.reset(bundle=school_bundle())
        fd = os.open("/tmp/school-fcm-secret.lock", os.O_RDWR | os.O_CREAT, 0o600)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            rc, out = self.h.run("status")
        finally:
            os.close(fd)
        self.assertEqual(rc, 1)
        self.assertIn("ABORT ANOTHER_RUN_IN_PROGRESS", out)
        self.assertEqual(self.h.ops(), [])

    def test_sourcing_is_refused(self):
        p = subprocess.run(["/bin/bash", "-c", f"source {self.h.script} status; echo rc=$?"],
                           env={"PATH": "/usr/bin:/bin"}, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        self.assertIn("ABORT SOURCED", p.stdout.decode())
        self.assertEqual(self.h.ops(), [])


if __name__ == "__main__":
    warnings.simplefilter("ignore", ResourceWarning)
    unittest.main(verbosity=2)
