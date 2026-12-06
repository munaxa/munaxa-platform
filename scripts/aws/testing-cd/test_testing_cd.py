"""Offline tests for Testing continuous deployment (report 2026-12-03-testing-continuous-deployment).

Standard library only, no network, no AWS: ECR, GitHub and ECS are fakes.

    python3 -I -m unittest discover -s scripts/aws/testing-cd -p 'test_*.py' -v
"""

import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import pins  # noqa: E402
import plan_guard  # noqa: E402
import resolve_images as ri  # noqa: E402
import run_migrations as rm  # noqa: E402

REG = "229251310592.dkr.ecr.eu-central-1.amazonaws.com"


def d(n):
    return "sha256:" + format(n, "064x")


def c(n):
    return format(n, "040x")


def current_pins(digest_of):
    return {"images": {k: f"{REG}/{ecr}@{digest_of(k)}" for _, (_, imgs) in ri.PRODUCTS.items() for k, (ecr, _) in imgs.items()}}


class FakeWorld:
    """ECR: every repository has the images of `builds` [(commit, digest base, pushed)];
    GitHub: commits in `main` order (oldest first), `published` commits had a successful run."""

    def __init__(self, builds, main, published, partial=()):
        self.builds, self.main, self.published, self.partial = builds, main, published, set(partial)
        self.calls = []
        self.event, self.head_repo = "workflow_run", None

    def images(self, repository):
        out = []
        for i, (commit, base, pushed) in enumerate(self.builds):
            if (repository, commit) in self.partial:
                continue
            suffix = "-nonprod" if repository == "munaxa-school/admin" else ""
            out.append(([f"testing-{commit[:7]}{suffix}", f"testing-sha-{commit}{suffix}"], d(base + hash(repository) % 997), pushed))
        return out

    def gh(self, path):
        self.calls.append(path)
        if "/compare/" in path:
            base, head = path.rsplit("/compare/", 1)[1].split("...")
            idx = {x: i for i, x in enumerate(self.main)}
            if base not in idx and base != "main":
                return None
            h = len(self.main) - 1 if head == "main" else idx.get(head)
            if h is None:
                return None
            b = idx[base]
            return {"status": "identical" if h == b else ("ahead" if h > b else "behind")}
        if "/runs?" in path:
            sha = path.split("head_sha=")[1].split("&")[0]
            repo = path.split("/repos/munaxa/")[1].split("/")[0]
            event = self.event if self.event != "workflow_run" or repo != "munaxa-school" else "push"
            runs = [{"head_sha": sha, "conclusion": "success", "head_branch": "main", "event": event,
                     "path": ".github/workflows/publish-images-testing.yml",
                     "head_repository": {"full_name": self.head_repo or f"munaxa/{repo}"},
                     "repository": {"full_name": f"munaxa/{repo}"}}] if sha in self.published else []
            return {"workflow_runs": runs}
        raise AssertionError(path)


def world_pins(world, commit):
    """Pins of every product at `commit` in `world`."""
    table = {}
    for _, (_, imgs) in ri.PRODUCTS.items():
        for k, (ecr, suffix) in imgs.items():
            for tags, digest, _ in world.images(ecr):
                if f"testing-sha-{commit}{suffix}" in tags:
                    table[k] = f"{REG}/{ecr}@{digest}"
    return {"images": table}


class Resolve(unittest.TestCase):
    def setUp(self):
        self.old, self.new = c(1), c(2)
        self.world = FakeWorld([(self.old, 100, "2026-12-01T10:00:00+00:00"), (self.new, 200, "2026-12-03T10:00:00+00:00")],
                               main=[self.old, self.new], published={self.old, self.new})
        self.cur = world_pins(self.world, self.old)

    def run_(self):
        return ri.resolve(self.cur, images=self.world.images, gh=self.world.gh, log=lambda *_: None)

    def test_a_newer_published_build_on_main_is_chosen_for_every_product(self):
        out = self.run_()
        self.assertEqual(set(out["changed"]), set(ri.PRODUCTS))
        self.assertEqual(out["images"], world_pins(self.world, self.new)["images"])
        self.assertEqual(out["migrate_changed"], sorted(ri.PRODUCTS))

    def test_nothing_newer_changes_nothing(self):
        self.cur = world_pins(self.world, self.new)
        out = self.run_()
        self.assertEqual(out["changed"], {})
        self.assertEqual(out["images"], self.cur["images"])

    def test_without_a_successful_publish_run_it_stays(self):
        self.world.published = {self.old}
        self.assertEqual(self.run_()["changed"], {})

    def test_a_run_from_another_event_or_repository_does_not_count(self):
        self.world.event = "schedule"
        self.assertEqual(self.run_()["changed"], {})
        self.world.event, self.world.head_repo = "workflow_run", "someone/fork"
        self.assertEqual(self.run_()["changed"], {})

    def test_school_publishes_on_push_and_the_others_after_ci(self):
        # Re-review N-1: School's publish workflow runs on push to main.
        self.assertIn("school", self.run_()["changed"])
        self.world.event = "push"  # a push-started run elsewhere does not count
        self.assertEqual(set(self.run_()["changed"]), {"school"})

    def test_a_commit_not_on_main_is_never_deployed(self):
        self.world.main = [self.old]
        self.assertEqual(self.run_()["changed"], {})

    def test_never_back_to_an_older_build_pushed_last(self):
        # The older commit's publish finished last: it is first by push time but behind Testing.
        self.world.builds = [(self.old, 100, "2026-12-04T10:00:00+00:00"), (self.new, 200, "2026-12-03T10:00:00+00:00")]
        self.cur = world_pins(self.world, self.new)
        self.assertEqual(self.run_()["changed"], {})

    def test_an_incomplete_set_of_images_is_skipped(self):
        self.world.partial = {("munaxa-work/admin", self.new)}
        out = self.run_()
        self.assertNotIn("work", out["changed"])
        self.assertIn("identity", out["changed"])
        for k in ("work_api", "work_admin", "work_migrate"):
            self.assertEqual(out["images"][k], self.cur["images"][k])

    def test_an_image_testing_does_not_run_yet_is_left_out(self):
        # The Work portals before they run in Testing: no pin, possibly no ECR repository yet.
        for k in ("work_employee_portal", "work_manager_portal"):
            self.cur["images"][k] = ""
        world_images = self.world.images

        def images(ecr):
            if ecr.startswith("munaxa-work/") and ecr.endswith("-portal"):
                raise AssertionError("an image Testing does not run must not be looked up")
            return world_images(ecr)
        out = ri.resolve(self.cur, images=images, gh=self.world.gh, log=lambda *_: None)
        self.assertIn("work", out["changed"])
        self.assertEqual(out["images"]["work_employee_portal"], "")
        self.assertEqual(out["images"]["work_manager_portal"], "")

    def test_school_admin_uses_the_nonprod_build(self):
        out = self.run_()
        self.assertIn("munaxa-school/admin@", out["images"]["school_admin"])
        self.assertEqual(out["images"]["school_admin"], world_pins(self.world, self.new)["images"]["school_admin"])

    def test_malformed_current_pins_are_refused(self):
        self.cur["images"]["work_api"] = "docker.io/evil/api:latest"
        with self.assertRaises(ri.Refuse):
            self.run_()
        del self.cur["images"]["work_api"]
        with self.assertRaises(ri.Refuse):
            self.run_()

    def test_an_unknown_current_commit_still_requires_main_and_a_run(self):
        self.cur = {"images": {k: f"{REG}/{v.split('/', 1)[1].split('@')[0]}@{d(9)}" for k, v in self.cur["images"].items()}}
        out = self.run_()
        self.assertEqual(set(out["changed"]), set(ri.PRODUCTS))
        self.assertTrue(all(v["from"] is None for v in out["changed"].values()))


class DocsArtifacts(unittest.TestCase):
    """Docs digests come from its publish runs' digest-<target> artifacts (its ECR repositories are
    Docs Production tagged, so no deployer may read them)."""

    def run_doc(self, sha, rid, event="workflow_run", repo="munaxa/munaxa-docs", path=".github/workflows/publish-images-testing.yml"):
        return {"id": rid, "head_sha": sha, "conclusion": "success", "head_branch": "main", "event": event, "path": path,
                "head_repository": {"full_name": repo}, "repository": {"full_name": repo}, "updated_at": f"2026-12-0{rid}T00:00:00Z"}

    def setUp(self):
        self.runs = [self.run_doc(c(3), 3), self.run_doc(c(2), 2), self.run_doc(c(1), 1),
                     self.run_doc(c(7), 7, event="pull_request"), self.run_doc(c(8), 8, repo="evil/munaxa-docs")]
        self.files = {3: f"{REG}/munaxa-docs/api@{d(3)}\n", 1: f"{REG}/munaxa-docs/api@{d(1)}\n",
                      7: f"{REG}/munaxa-docs/api@{d(7)}\n", 8: f"{REG}/munaxa-docs/api@{d(8)}\n"}
        self.shas = {}

    def gh(self, path):
        if "/workflows/publish-images-testing.yml/runs?" in path:
            return {"workflow_runs": self.runs}
        rid = int(path.split("/runs/")[1].split("/")[0])
        if rid not in self.files:  # run 2 published nothing (documentation only)
            return {"artifacts": []}
        return {"artifacts": [{"id": 100 + rid, "name": "digest-api", "expired": False, "workflow_run": {"id": rid}}]}

    def read(self, repo, artifact_id, member):
        self.assertEqual(repo, "munaxa-docs")
        rid = artifact_id - 100
        if member == "api.sha":
            return self.shas.get(rid, f"{c(rid)}\n")
        self.assertEqual(member, "api")
        return self.files[rid]

    def images(self):
        return ri.artifact_images("munaxa-docs/api", gh=self.gh, read=self.read, _runs={})

    def test_digests_of_successful_main_runs_become_testing_sha_tags(self):
        self.assertEqual(self.images(), [([f"testing-sha-{c(3)}"], d(3), "2026-12-03T00:00:00Z"),
                                         ([f"testing-sha-{c(1)}"], d(1), "2026-12-01T00:00:00Z")])

    def test_a_digest_of_another_repository_is_refused(self):
        self.files[3] = f"{REG}/munaxa-docs/web@{d(3)}\n"
        with self.assertRaises(ri.Refuse):
            self.images()
        self.files[3] = f"docker.io/evil/api@{d(3)}\n"
        with self.assertRaises(ri.Refuse):
            self.images()

    def test_the_commit_comes_from_the_artifact_not_the_run(self):
        # A dispatched run builds its sha input while its head_sha is main's head (review 02 M-1).
        self.shas[3] = f"{c(9)}\n"
        self.assertEqual(self.images()[0][0], [f"testing-sha-{c(9)}"])

    def test_an_artifact_without_its_commit_is_skipped_and_a_bad_one_refused(self):
        self.shas[3] = None
        self.assertEqual([t for t, _, _ in self.images()], [[f"testing-sha-{c(1)}"]])
        self.shas[3] = "main\n"
        with self.assertRaises(ri.Refuse):
            self.images()

    def test_downloads_only_from_github_artifact_storage(self):
        self.assertEqual(ri.ARTIFACT_HOSTS, (".blob.core.windows.net", ".actions.githubusercontent.com"))

    def test_only_docs_repositories_use_artifacts(self):
        self.assertEqual(set(ri.DOCS_ARTIFACTS), {ecr for ecr, _ in ri.PRODUCTS["docs"][1].values()})
        self.assertFalse(any(r.startswith("munaxa-docs/") for p, (_, imgs) in ri.PRODUCTS.items() if p != "docs"
                             for r, _ in imgs.values()))

    def test_the_token_never_follows_the_download_redirect(self):
        with open(os.path.join(os.path.dirname(__file__), "resolve_images.py"), encoding="utf-8") as f:
            src = f.read()
        body = src[src.index("def artifact_file"):src.index("# --- Docs")]
        self.assertIn("_NoRedirect", body)
        self.assertIn('headers={"User-Agent": "munaxa-testing-cd"}', body)


def td_change(before_image, after_image, extra_after=None, actions=("delete", "create")):
    def defs(img, extra=None):
        cdef = {"name": "api", "image": img, "environment": [{"name": "B", "value": "2"}, {"name": "A", "value": "1"}],
                "essential": True, "mountPoints": []}
        if extra:
            cdef.update(extra)
        return json.dumps([cdef])
    return {"address": "module.work_api[0].aws_ecs_task_definition.this", "mode": "managed", "type": "aws_ecs_task_definition",
            "change": {"actions": list(actions),
                       "before": {"family": "munaxa-nonprod-work-api", "cpu": "256", "arn": "x:1", "revision": 1,
                                  "container_definitions": defs(before_image)},
                       "after": {"family": "munaxa-nonprod-work-api", "cpu": "256",
                                 "container_definitions": defs(after_image, extra_after).replace('{"name": "B", "value": "2"}, {"name": "A", "value": "1"}', '{"name": "A", "value": "1"}, {"name": "B", "value": "2"}')},
                       "after_unknown": {"arn": True, "revision": True, "id": True}}}


class Guard(unittest.TestCase):
    A, B = f"{REG}/munaxa-work/api@{d(1)}", f"{REG}/munaxa-work/api@{d(2)}"

    def test_an_image_only_replacement_is_allowed(self):
        allowed, refused = plan_guard.guard({"resource_changes": [td_change(self.A, self.B)]}, False, {self.B})
        self.assertEqual(refused, [])
        self.assertEqual(len(allowed), 1)

    def test_an_environment_change_is_refused(self):
        _, refused = plan_guard.guard({"resource_changes": [td_change(self.A, self.B, {"environment": [{"name": "A", "value": "evil"}]})]}, False, {self.B})
        self.assertEqual(len(refused), 1)

    def test_a_foreign_image_is_refused(self):
        _, refused = plan_guard.guard({"resource_changes": [td_change(self.A, "docker.io/evil/api:latest")]}, False, {self.B})
        self.assertIn("not an ECR digest", refused[0][1])

    def test_another_repository_or_an_unlisted_digest_is_refused(self):
        other = f"{REG}/munaxa-work/admin@{d(2)}"
        _, refused = plan_guard.guard({"resource_changes": [td_change(self.A, other)]}, False, {other})
        self.assertIn("another image repository", refused[0][1])
        _, refused = plan_guard.guard({"resource_changes": [td_change(self.A, self.B)]}, False, {self.A})
        self.assertIn("not one of the pins", refused[0][1])

    def test_a_task_attribute_change_is_refused(self):
        rc = td_change(self.A, self.B)
        rc["change"]["after"]["task_role_arn"] = "arn:aws:iam::229251310592:role/other"
        _, refused = plan_guard.guard({"resource_changes": [rc]}, False, {self.B})
        self.assertEqual(len(refused), 1)

    def test_fault_injection_left_to_its_aws_default_may_be_unknown(self):
        # First real run: the provider plans enable_fault_injection unknown on every replacement.
        rc = td_change(self.A, self.B)
        rc["change"]["before"]["enable_fault_injection"] = False
        rc["change"]["after_unknown"]["enable_fault_injection"] = True
        allowed, refused = plan_guard.guard({"resource_changes": [rc]}, False, {self.B})
        self.assertEqual((len(allowed), refused), (1, []))
        rc["change"]["before"]["enable_fault_injection"] = True  # not the default: refused
        self.assertEqual(len(plan_guard.guard({"resource_changes": [rc]}, False, {self.B})[1]), 1)
        rc["change"]["before"]["enable_fault_injection"] = False
        del rc["change"]["after_unknown"]["enable_fault_injection"]
        rc["change"]["after"]["enable_fault_injection"] = True  # a known change: refused
        self.assertEqual(len(plan_guard.guard({"resource_changes": [rc]}, False, {self.B})[1]), 1)
        rc["change"]["after"].pop("enable_fault_injection")
        rc["change"]["after_unknown"]["network_mode"] = True  # any other unknown: refused
        self.assertEqual(len(plan_guard.guard({"resource_changes": [rc]}, False, {self.B})[1]), 1)

    def test_a_volume_left_to_its_aws_default_matches(self):
        # First Identity deploy: identity-probe's hand-off volume plans configure_at_launch unknown.
        rc = td_change(self.A, self.B)
        rc["change"]["before"]["volume"] = [{"name": "stage-e-handoff", "configure_at_launch": False, "host_path": "",
                                             "docker_volume_configuration": [], "efs_volume_configuration": [],
                                             "fsx_windows_file_server_volume_configuration": []}]
        rc["change"]["after"]["volume"] = [{"name": "stage-e-handoff", "host_path": None, "docker_volume_configuration": [],
                                            "efs_volume_configuration": [], "fsx_windows_file_server_volume_configuration": []}]
        rc["change"]["after_unknown"]["volume"] = [{"configure_at_launch": True}]
        allowed, refused = plan_guard.guard({"resource_changes": [rc]}, False, {self.B})
        self.assertEqual((len(allowed), refused), (1, []))
        rc["change"]["after"]["volume"][0]["configure_at_launch"] = True  # configured at launch: refused
        _, refused = plan_guard.guard({"resource_changes": [rc]}, False, {self.B})
        self.assertIn("volume changes (configure_at_launch)", refused[0][1])
        rc["change"]["after"]["volume"][0].pop("configure_at_launch")
        rc["change"]["after"]["volume"][0]["host_path"] = "/etc"  # any other volume change: refused
        self.assertEqual(len(plan_guard.guard({"resource_changes": [rc]}, False, {self.B})[1]), 1)
        rc["change"]["after"]["volume"][0]["host_path"] = None
        rc["change"]["after"]["volume"].append({"name": "other"})  # another volume: refused
        self.assertEqual(len(plan_guard.guard({"resource_changes": [rc]}, False, {self.B})[1]), 1)

    def test_empty_and_unset_attributes_are_the_same(self):
        # Second real run: state holds "" or {} where the plan has null (ipc_mode, pid_mode,
        # task_role_arn, tags).
        rc = td_change(self.A, self.B)
        rc["change"]["before"].update({"ipc_mode": "", "pid_mode": "", "task_role_arn": "", "tags": {}})
        rc["change"]["after"].update({"ipc_mode": None, "pid_mode": None, "task_role_arn": None, "tags": None})
        allowed, refused = plan_guard.guard({"resource_changes": [rc]}, False, {self.B})
        self.assertEqual((len(allowed), refused), (1, []))
        rc["change"]["after"]["task_role_arn"] = "arn:aws:iam::229251310592:role/other"  # a real value: refused
        self.assertEqual(len(plan_guard.guard({"resource_changes": [rc]}, False, {self.B})[1]), 1)
        rc["change"]["after"]["task_role_arn"] = None
        rc["change"]["after"]["tags"] = {"Owner": "x"}
        self.assertEqual(len(plan_guard.guard({"resource_changes": [rc]}, False, {self.B})[1]), 1)

    def test_a_replacement_without_an_image_change_is_refused(self):
        _, refused = plan_guard.guard({"resource_changes": [td_change(self.A, self.A)]}, False, {self.B})
        self.assertEqual(len(refused), 1)

    def service(self, changes):
        before = {"name": "work-api", "task_definition": "x:1", "desired_count": 1}
        after = dict(before, task_definition=None, **changes)
        return {"address": "module.work_api[0].aws_ecs_service.this[0]", "mode": "managed", "type": "aws_ecs_service",
                "change": {"actions": ["update"], "before": before, "after": after, "after_unknown": {"task_definition": True}}}

    def test_services_change_only_their_task_definition_and_only_when_up(self):
        plan = {"resource_changes": [self.service({})]}
        self.assertEqual(plan_guard.guard(plan, True, {self.B})[1], [])
        self.assertEqual(len(plan_guard.guard(plan, False, {self.B})[1]), 1)
        self.assertEqual(len(plan_guard.guard({"resource_changes": [self.service({"desired_count": 5})]}, True, {self.B})[1]), 1)

    def test_anything_else_is_refused(self):
        for typ, actions in (("aws_iam_role", ["update"]), ("aws_security_group", ["create"]), ("aws_lb", ["delete"]),
                             ("aws_ecs_task_definition", ["delete"]), ("aws_ecs_task_definition", ["create"])):
            with self.subTest(type=typ, actions=actions):
                rc = {"address": f"{typ}.x", "mode": "managed", "type": typ,
                      "change": {"actions": actions, "before": {}, "after": {}, "after_unknown": {}}}
                self.assertEqual(len(plan_guard.guard({"resource_changes": [rc]}, True, {self.B})[1]), 1)

    def test_no_ops_and_reads_are_ignored(self):
        rcs = [{"address": "a", "mode": "managed", "type": "aws_lb", "change": {"actions": ["no-op"]}},
               {"address": "b", "mode": "data", "type": "aws_x", "change": {"actions": ["read"]}}]
        self.assertEqual(plan_guard.guard({"resource_changes": rcs}, False, {self.B}), ([], []))


class Pins(unittest.TestCase):
    def test_seed_reads_the_tfvars_map(self):
        with open(os.path.join(HERE, "..", "..", "..", "infra", "aws", "stack", "envs", "nonprod.tfvars"), encoding="utf-8") as f:
            p = pins.seed(f.read())
        self.assertEqual(pins.check(p), "")
        self.assertEqual(sorted(p["images"]), sorted(pins.KEYS))

    def test_the_key_lists_agree(self):
        self.assertEqual(sorted(pins.KEYS), sorted(ri.PIN_KEYS))

    def test_fill_takes_a_new_image_from_tfvars_and_keeps_recorded_ones(self):
        recorded = {"images": {k: f"{REG}/{pins.REPOS[k]}@{d(1)}" for k in pins.KEYS if not k.startswith("work_") or k in ("work_api", "work_admin", "work_migrate")}}
        recorded["images"]["work_manager_portal"] = ""
        seeded = {"images": {k: f"{REG}/{pins.REPOS[k]}@{d(2)}" for k in pins.KEYS}}
        filled = pins.fill(recorded, seeded)
        self.assertEqual(pins.check(filled), "")
        self.assertEqual(filled["images"]["work_api"], recorded["images"]["work_api"])  # a deployment wins
        self.assertEqual(filled["images"]["work_employee_portal"], seeded["images"]["work_employee_portal"])
        self.assertEqual(filled["images"]["work_manager_portal"], seeded["images"]["work_manager_portal"])

    def test_check_refuses_foreign_or_missing(self):
        p = {"images": {k: f"{REG}/{pins.REPOS[k]}@{d(1)}" for k in pins.KEYS}}
        self.assertEqual(pins.check(p), "")
        p["images"]["work_api"] = f"{REG}/munaxa-work/admin@{d(1)}"  # review L-2: bound to its repository
        self.assertNotEqual(pins.check(p), "")
        p["images"]["work_api"] = f"{REG}/munaxa-work/api@{d(1)}"
        p["images"]["work_api"] = "public.ecr.aws/x/y@" + d(1)
        self.assertNotEqual(pins.check(p), "")
        del p["images"]["work_api"]
        self.assertNotEqual(pins.check(p), "")


class Migrations(unittest.TestCase):
    def setUp(self):
        self.network = {"subnets": ["subnet-a", "subnet-b"], "migrate_groups": {"identity": "sg-i", "work": "sg-w"}, "docs_migrate_group": "sg-d"}
        self.pins = {"images": {"identity_migrate": f"{REG}/munaxa-identity/migrate@{d(1)}", "work_migrate": f"{REG}/munaxa-work/migrate@{d(2)}",
                                "docs_migrate": f"{REG}/munaxa-docs/migrate@{d(3)}"}}
        self.calls, self.exit = [], 0
        self.image = None

    def call(self, *args):
        self.calls.append(args)
        if args[1] == "describe-task-definition":
            fam = args[3]
            prod = fam.split("-")[2]
            return {"taskDefinition": {"status": "ACTIVE", "revision": 7, "taskDefinitionArn": f"arn:td/{fam}:7",
                                       "containerDefinitions": [{"image": self.image or self.pins["images"][f"{prod}_migrate"]}]}}
        if args[1] == "run-task":
            return {"tasks": [{"taskArn": "arn:aws:ecs:eu-central-1:229251310592:task/munaxa-nonprod/abcdef0123"}], "failures": []}
        if args[1] == "describe-tasks":
            return {"tasks": [{"lastStatus": "STOPPED", "containers": [{"exitCode": self.exit}]}]}
        raise AssertionError(args)

    def main(self, *products):
        import tempfile
        with tempfile.TemporaryDirectory() as t:
            n, p = os.path.join(t, "n.json"), os.path.join(t, "p.json")
            for path, value in ((n, self.network), (p, self.pins)):
                with open(path, "w", encoding="utf-8") as f:
                    json.dump(value, f)
            return rm.main(["x", n, p, *products], call=self.call, sleep=lambda _: None)

    def test_runs_in_order_in_the_cluster_with_the_product_group(self):
        self.assertEqual(self.main("work", "identity"), 0)
        runs = [a for a in self.calls if a[1] == "run-task"]
        self.assertEqual([a[a.index("--task-definition") + 1] for a in runs], [f"arn:td/munaxa-nonprod-{p}-migrate:7" for p in ("identity", "work")])
        self.assertTrue(all(a[a.index("--cluster") + 1] == "munaxa-nonprod" for a in runs))
        self.assertIn('"sg-w"', runs[1][runs[1].index("--network-configuration") + 1])

    def test_docs_uses_its_own_group(self):
        self.assertEqual(self.main("docs"), 0)
        run = [a for a in self.calls if a[1] == "run-task"][0]
        self.assertIn('"sg-d"', run[run.index("--network-configuration") + 1])

    def test_a_revision_with_another_image_is_never_run(self):
        self.image = f"{REG}/munaxa-work/migrate@{d(9)}"
        self.assertEqual(self.main("work"), 1)
        self.assertFalse([a for a in self.calls if a[1] == "run-task"])

    def test_a_failed_migration_fails_and_stops(self):
        self.exit = 1
        self.assertEqual(self.main("identity", "work"), 1)
        self.assertEqual(len([a for a in self.calls if a[1] == "run-task"]), 1)

    def test_no_group_no_run(self):
        self.assertEqual(self.main("school"), 1)
        self.assertFalse([a for a in self.calls if a[1] == "run-task"])


ROOT = os.path.join(HERE, "..", "..", "..")


def read(*parts):
    with open(os.path.join(ROOT, *parts), encoding="utf-8") as f:
        return f.read()


class Structure(unittest.TestCase):
    """Order and placement the workflows must keep (security review 2026-12-03-testing-cd-security-review)."""

    def test_m1_pins_of_new_migrate_images_are_recorded_only_after_the_migrations(self):
        wf = read(".github", "workflows", "testing-deploy.yml")
        step = wf[wf.index("- name: New migrate images and their migrations"):wf.index("- name: Deploy the new images")]
        run = step.index("run_migrations.py")
        put = step.index("put-pins.sh\" . cd/step1.json")
        self.assertLess(run, put)
        self.assertEqual(step.count("put-pins.sh"), 1)
        self.assertLess(step.index("if deployer python3"), run)
        self.assertLess(put, step.index("\n          else\n"))
        self.assertIn("plan-and-apply.sh\" cd/current.json up", step[step.index("\n          else\n"):])
        self.assertNotIn("put-pins", read("scripts", "aws", "testing-cd", "plan-and-apply.sh").split("# The caller records", 1)[0])

    def test_terraform_runs_as_the_ci_role_never_with_the_deployer_keys(self):
        # The stack's provider and backend assume the deployer, which cannot assume itself (first
        # real run, 3 Dec: AccessDenied sts:SetSourceIdentity). The deployer's keys reach only the
        # AWS CLI steps, through deployer(); no step exports them before Terraform runs.
        wf = read(".github", "workflows", "testing-deploy.yml")
        deploy = wf[wf.index("\n  deploy:"):]
        for name in ("terraform init, and is Testing up", "New migrate images and their migrations", "Deploy the new images"):
            step = deploy[deploy.index(f"- name: {name}"):]
            step = step[:step.index("\n      - ", 10)] if "\n      - " in step[10:] else step
            self.assertNotIn("export AWS_ACCESS_KEY_ID", step, name)
            self.assertIn("deployer() { env AWS_ACCESS_KEY_ID=", step, name)
        session = read(".github", "workflows", "aws-session.yml")
        mig = session[session.index("- name: Run the migrations"):]
        self.assertLess(mig.index("terraform output -json run_task_network"), mig.index("export AWS_ACCESS_KEY_ID"))

    def test_h1_both_workflows_use_the_deployment_role_in_its_own_environment(self):
        wf = read(".github", "workflows", "testing-deploy.yml")
        self.assertNotIn("aws-nonprod-session", wf)
        self.assertNotIn("vars.AWS_", wf)
        self.assertIn("munaxa-shared-ci-nonprod-cd", wf)
        session = read(".github", "workflows", "aws-session.yml")
        migrate = session[session.index("\n  migrate:\n"):]
        self.assertIn("environment: aws-nonprod-cd", migrate)
        self.assertIn("munaxa-shared-deployer-nonprod-cd", migrate)
        self.assertNotIn("ecs run-task", session[:session.index("\n  migrate:\n")])

    def test_m2_the_zone_cannot_be_destroyed_by_terraform(self):
        edge = read("infra", "aws", "stack", "edge.tf")
        zone = edge[edge.index('resource "aws_route53_zone" "edge"'):]
        zone = zone[:zone.index("\n}\n")]
        self.assertRegex(zone, r"lifecycle \{\s*prevent_destroy = true\s*\}")

    def test_l3_the_session_allows_only_the_edge_record(self):
        session = read(".github", "workflows", "aws-session.yml")
        self.assertIn('.address == "aws_route53_record.edge[0]"', session)
        self.assertNotIn('"aws_route53_record"', session)


if __name__ == "__main__":
    unittest.main()
