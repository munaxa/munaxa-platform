#!/usr/bin/env python3
"""Offline tests of scripts/aws/owner/identity-resend-secret.sh. No AWS call, no network.

Same harness as test_identity_sso_secrets.py (the fake CLI fake_aws.py, the two test-only
substitutions `AWS = find_cli()` and the body of `ask()`). The identity bundle is seeded the way
identity-sso-secrets.sh left it on 29 Nov (version 3a9814de, now pinned as 6619f4e2: the base keys, MFA_ENCRYPTION_KEYS and
both company sign-in client secrets); docs-api holds MAIL_RESEND_API_KEY at its pinned version.

    python3 scripts/aws/owner/test/test_identity_resend_secret.py
"""
import fcntl, glob, json, os, shutil, subprocess, sys, unittest, warnings

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import test_docs_testing_secrets as base  # noqa: E402
import test_identity_sso_secrets as sso  # noqa: E402

SCRIPT = os.path.join(HERE, "..", "identity-resend-secret.sh")
BUNDLE = "munaxa-nonprod/identity"
DOCS = "munaxa-nonprod/docs-api"
BASE = "6619f4e2-acbd-4f97-b499-bb9aa0f306e1"            # identity version Testing pins (SSO keys + the Resend key)
DOCS_PINNED = "43690bf5-5c66-4e83-8b21-9263f523816c"     # nonprod.tfvars secret_version_ids.docs-api
DOCS_NEWER = "11111111-2222-4333-8444-555555555555"
RESEND = "re_FAKEVALUE_docs_Abcdefghijklmnop1234"
RESEND_NEWER = "re_FAKEVALUE_newer_Zyxwvutsrqponm9876"
TYPED = "re_FAKEVALUE_typed_Qwertyuiopasdfg5555"
KEY = "IDENTITY_EMAIL_RESEND_API_KEY"
SSO_KEYS = ["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET"]


def identity_bundle(**override):
    b = sso.stage_c()
    b["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET"] = sso.MS
    b["IDENTITY_SSO_GOOGLE_CLIENT_SECRET"] = sso.GOOGLE
    b.update(override)
    return {k: v for k, v in b.items() if v is not None}


def docs_bundle(resend=RESEND):
    return {"DATABASE_URL": f"postgresql://docs_app:{sso.rnd()}@{base.HOST}:5432/docs?sslmode=require",
            "JWT_ACCESS_SECRET": sso.rnd(), "MAIL_RESEND_API_KEY": resend, "CONTROL_PLANE_TOKEN": sso.rnd()}


class ResendHarness(base.Harness):
    def __init__(self):
        saved = base.SCRIPT
        base.SCRIPT = SCRIPT
        try:
            super().__init__()
        finally:
            base.SCRIPT = saved

    def reset(self, account="229251310592", identity=None, version=BASE, docs=None, docs_versions=None):
        secrets = {
            BUNDLE: {"arn": f"arn:aws:secretsmanager:eu-central-1:229251310592:secret:{BUNDLE}-sn5umm",
                     "kms": base.KMS, "versions": []},
            DOCS: {"arn": f"arn:aws:secretsmanager:eu-central-1:229251310592:secret:{DOCS}-e4eCkd",
                   "kms": base.KMS, "versions": docs_versions or []},
        }
        if identity is not None:
            secrets[BUNDLE]["versions"].append({"id": version, "string": json.dumps(identity), "stages": ["AWSCURRENT"]})
        if docs is not None and not docs_versions:
            secrets[DOCS]["versions"].append({"id": DOCS_PINNED, "string": json.dumps(docs), "stages": ["AWSCURRENT"]})
        json.dump({"account": account, "db_host": base.HOST, "secrets": secrets, "faults": {}}, open(self.state, "w"))
        if os.path.exists(self.state + ".ops"):
            os.remove(self.state + ".ops")

    def seed(self, identity=None, docs=None, **kw):
        i = identity if identity is not None else identity_bundle()
        d = docs if docs is not None else docs_bundle()
        self.reset(identity=i, docs=d, **kw)
        return i, d

    def run(self, *args, answers=()):
        with open(self.answers, "w") as f:
            f.write("\n".join(answers))
        before = set(glob.glob("/tmp/identity-resend-cli-*"))
        env = {"PATH": "/usr/bin:/bin", "AWS_CONTAINER_CREDENTIALS_RELATIVE_URI": "/fake-credentials"}
        p = subprocess.run(["/bin/bash", "-p", self.script, *args], env=env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=120)
        left = set(glob.glob("/tmp/identity-resend-cli-*")) - before
        assert not left, "CLI temporary home left behind"
        return p.returncode, p.stdout.decode()


class IdentityResendSecretTest(unittest.TestCase):
    def setUp(self):
        self.h = ResendHarness()

    def tearDown(self):
        shutil.rmtree(self.h.dir, ignore_errors=True)

    def assertClean(self, out):
        self.assertNotIn("FAKEVALUE", out)
        self.assertNotIn("re_FAKE", out)
        for v in self.h.all_values():
            if len(v) >= 16:
                self.assertNotIn(v, out)
        self.assertFalse(any(o["leak"] for o in self.h.ops()), "a value reached a CLI argument or environment")
        self.assertNotIn("Traceback", out)

    def writes(self):
        return [o for o in self.h.ops() if o["op"] in ("put-secret-value", "create-secret", "delete-secret",
                                                         "update-secret", "update-secret-version-stage")]

    def copy(self, word="COPY"):
        return self.h.run("copy-from-docs", answers=[word])

    def stages(self, name=BUNDLE):
        return [v["stages"] for v in self.h.secrets()[name]["versions"]]

    def docs_untouched(self, versions_before):
        self.assertEqual(self.h.secrets()[DOCS]["versions"], versions_before)

    # ---- copy-from-docs --------------------------------------------------------------------------
    def test_copy_adds_the_docs_key_and_keeps_every_other_key(self):
        before, _ = self.h.seed()
        docs_before = self.h.secrets()[DOCS]["versions"]
        rc, out = self.copy()
        self.assertEqual(rc, 0, out)
        after = self.h.current(BUNDLE)
        self.assertEqual(sorted(after), sorted(list(before) + [KEY]))
        self.assertEqual(after[KEY], RESEND)
        self.assertEqual({k: v for k, v in after.items() if k != KEY}, before)
        self.assertEqual(self.stages(), [["AWSPREVIOUS"], ["AWSCURRENT"]])
        self.assertEqual(len(self.writes()), 1)
        self.docs_untouched(docs_before)
        cur = [v["id"] for v in self.h.secrets()[BUNDLE]["versions"] if "AWSCURRENT" in v["stages"]][0]
        self.assertIn("COPIED VERIFIED", out)
        self.assertIn(f"version_id      identity {cur}   (AWSCURRENT; {BASE} is AWSPREVIOUS)", out)
        self.assertIn(f"changed_key     {KEY}", out)
        self.assertIn(f"optional_keys   {KEY} {' '.join(sorted(SSO_KEYS))}", out)
        self.assertClean(out)

    def test_copy_works_without_company_sign_in_keys(self):
        before, _ = self.h.seed(identity=sso.stage_c())
        rc, out = self.copy()
        self.assertEqual(rc, 0, out)
        self.assertEqual(sorted(self.h.current(BUNDLE)), sorted(list(before) + [KEY]))
        self.assertClean(out)

    def test_copy_reads_the_pinned_docs_version_not_a_newer_one(self):
        pinned, newer = docs_bundle(), docs_bundle(RESEND_NEWER)
        self.h.reset(identity=identity_bundle(), docs_versions=[
            {"id": DOCS_PINNED, "string": json.dumps(pinned), "stages": ["AWSPREVIOUS"]},
            {"id": DOCS_NEWER, "string": json.dumps(newer), "stages": ["AWSCURRENT"]}])
        rc, out = self.copy()
        self.assertEqual(rc, 0, out)
        self.assertEqual(self.h.current(BUNDLE)[KEY], RESEND)
        self.assertClean(out)

    def test_docs_placeholder_is_refused_and_nothing_written(self):
        self.h.seed(docs=docs_bundle("pending-resend-key-" + "x" * 32))
        rc, out = self.copy()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT DOCS_VALUE_IS_NOT_A_RESEND_KEY", out)
        self.assertIn("NOTHING WRITTEN BY THIS STEP", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_docs_without_the_key_or_pinned_version_is_refused(self):
        d = docs_bundle()
        del d["MAIL_RESEND_API_KEY"]
        self.h.seed(docs=d)
        rc, out = self.copy()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT DOCS_KEY_MISSING", out)
        self.h.reset(identity=identity_bundle(), docs_versions=[
            {"id": DOCS_NEWER, "string": json.dumps(docs_bundle()), "stages": ["AWSCURRENT"]}])
        rc, out = self.copy()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT DOCS_PINNED_VERSION_MISSING", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_copy_when_present_is_refused(self):
        self.h.seed(identity=identity_bundle(**{KEY: RESEND}))
        rc, out = self.copy()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT KEY_ALREADY_PRESENT", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_not_confirmed_reads_and_writes_nothing(self):
        self.h.seed()
        rc, out = self.copy(word="copy")
        self.assertEqual(rc, 1)
        self.assertIn("ABORT NOT_CONFIRMED", out)
        self.assertEqual([o for o in self.h.ops() if o["op"] == "get-secret-value"], [])
        self.assertEqual(self.writes(), [])

    def test_base_other_than_the_sso_version_is_refused(self):
        self.h.seed(version="80914756-68cd-420d-8094-0fd49afe3492")  # the pre-SSO stage C version
        rc, out = self.copy()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT BASE_NOT_PINNED_VERSION", out)
        self.assertEqual([o for o in self.h.ops() if o["op"] == "get-secret-value"], [])
        self.assertEqual(self.writes(), [])

    def test_unknown_extra_key_in_identity_is_refused(self):
        self.h.seed(identity=identity_bundle(SOMETHING_ELSE="x" * 40))
        rc, out = self.copy()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT CURRENT_BUNDLE_NOT_AS_EXPECTED KEYS", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    # ---- add-key / replace-key (typed) -----------------------------------------------------------
    def test_add_typed_key(self):
        before, _ = self.h.seed()
        rc, out = self.h.run("add-key", answers=["ADD", TYPED])
        self.assertEqual(rc, 0, out)
        self.assertEqual(self.h.current(BUNDLE)[KEY], TYPED)
        self.assertEqual({k: v for k, v in self.h.current(BUNDLE).items() if k != KEY}, before)
        self.assertIn("ADDED VERIFIED", out)
        self.assertClean(out)

    def test_typed_malformed_key_is_refused(self):
        self.h.seed()
        for bad in ("", "re_short", "sk_" + "a" * 30, "re_has space here 1234567890", sso.MS):
            rc, out = self.h.run("add-key", answers=["ADD", bad])
            self.assertEqual(rc, 1, bad)
            self.assertIn("RESEND_KEY_FORMAT", out)
        self.assertEqual(self.writes(), [])

    def test_replace_changes_only_that_key(self):
        before, _ = self.h.seed(identity=identity_bundle(**{KEY: RESEND}))
        rc, out = self.h.run("replace-key", answers=["REPLACE", TYPED])
        self.assertEqual(rc, 0, out)
        after = self.h.current(BUNDLE)
        self.assertEqual(after[KEY], TYPED)
        self.assertEqual({k: v for k, v in after.items() if k != KEY}, {k: v for k, v in before.items() if k != KEY})
        rc, out = self.h.run("replace-key", answers=["REPLACE", TYPED])
        self.assertEqual(rc, 1)  # the base moved: the constant must follow the pin first
        self.assertIn("ABORT BASE_NOT_PINNED_VERSION", out)
        self.assertClean(out)

    def test_replace_missing_is_refused(self):
        self.h.seed()
        rc, out = self.h.run("replace-key", answers=["REPLACE", TYPED])
        self.assertEqual(rc, 1)
        self.assertIn("ABORT KEY_NOT_PRESENT", out)
        self.assertEqual(self.writes(), [])

    # ---- status, usage, environment ----------------------------------------------------------------
    def test_status_prints_key_names_only(self):
        self.h.seed(identity=identity_bundle(**{KEY: RESEND}))
        rc, out = self.h.run("status")
        self.assertEqual(rc, 0, out)
        self.assertIn(f"optional_keys   {' '.join(SSO_KEYS)} {KEY}", out)
        self.assertIn("bundle_check    ok", out)
        self.assertEqual(self.writes(), [])
        self.assertClean(out)

    def test_other_modes_and_arguments_are_refused(self):
        self.h.seed()
        for args in ((), ("copy",), ("copy-from-docs", "extra"), ("add-key", KEY), ("status", "x"), ("delete",)):
            rc, out = self.h.run(*args)
            self.assertEqual(rc, 2, args)
            self.assertIn("ABORT USAGE", out)
        self.assertEqual(self.h.ops(), [])

    def test_wrong_account_stops_before_any_secret_call(self):
        self.h.reset(account="111111111111", identity=identity_bundle(), docs=docs_bundle())
        rc, out = self.copy()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT WRONG_ACCOUNT", out)
        self.assertEqual([o for o in self.h.ops() if o["service"] == "secretsmanager"], [])

    def test_cli_runs_with_an_allowlisted_environment(self):
        self.h.seed()
        self.assertEqual(self.copy()[0], 0)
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
        fd = os.open("/tmp/identity-resend-secret.lock", os.O_RDWR | os.O_CREAT, 0o600)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            rc, out = self.copy()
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
        rc, out = self.copy()
        self.assertEqual(rc, 1)
        self.assertIn("ABORT AFTER_WRITE_ATTEMPT", out)
        self.assertClean(out)

    def test_sourcing_is_refused(self):
        p = subprocess.run(["/bin/bash", "-c", f"source {self.h.script} status; echo rc=$?"],
                           env={"PATH": "/usr/bin:/bin"}, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
        self.assertIn("ABORT SOURCED", p.stdout.decode())
        self.assertEqual(self.h.ops(), [])


if __name__ == "__main__":
    warnings.simplefilter("ignore", ResourceWarning)
    unittest.main(verbosity=2)
