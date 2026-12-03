#!/usr/bin/env bash
# Munaxa Work in Testing (nonprod): create Work's product credential for Identity's organisation role
# API INSIDE AWS (munaxa-identity ADR-0009 M-4; infra/aws/stack/work-grant-transport.tf, owner steps
# 1 and 2), so the value never passes through Claude, a chat, a repository, a CI runner or a laptop.
# Generates one random credential (Python `secrets`, 48 bytes, base64url, 64 characters) and writes
# it as IDENTITY_PRODUCT_CREDENTIAL_WORK into munaxa-nonprod/identity and as
# IDENTITY_PRODUCT_CREDENTIAL into munaxa-nonprod/work-api: one new version of each bundle, every
# other key carried over byte for byte. Adapted from identity-sso-secrets.sh (same custody rules).
#
# Run it ONLY as the owner, in AWS CloudShell, eu-central-1, account 229251310592:
#     /bin/bash -p ./work-product-credential.sh <mode>
# Never `source` it, never paste its body, never run it in a Claude session or a CI runner.
#
# Modes:
#   add      Both writes. The operator types ADD first. Identity first, then work-api. Resumable: if
#            Identity already holds the credential (on top of the pinned version) and work-api does
#            not, the same value is read inside this process and only work-api is written.
#   status   Versions and whether each bundle holds its credential key (and whether the two match),
#            read inside this process; never a value.
#
# The running tasks keep their pinned versions (secret_version_ids) until a reviewed Testing PR names
# the new ones and sets identity_organisation_api = "enabled".
if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
  echo "ABORT SOURCED (run it as: /bin/bash -p ./work-product-credential.sh <mode>)"
  return 1
fi
set -euo pipefail
set +x
umask 077
ulimit -c 0 # no core file can ever hold a value
MODE=${1:-}
KEY_ARG=""
case "$MODE" in
  status|add) [[ $# -eq 1 ]] || { echo "ABORT USAGE add|status"; exit 2; } ;;
  *) echo "ABORT USAGE add|status"; exit 2 ;;
esac
unset TMPDIR PYTHONPATH PYTHONHOME PYTHONSTARTUP PYTHONINSPECT PYTHONWARNINGS AWS_PROFILE AWS_ENDPOINT_URL \
  AWS_ENDPOINT_URL_SECRETS_MANAGER AWS_ENDPOINT_URL_STS AWS_ENDPOINT_URL_RDS AWS_CA_BUNDLE AWS_ACCESS_KEY_ID \
  AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN LD_PRELOAD LD_LIBRARY_PATH OPENSSL_CONF SSL_CERT_FILE \
  SSL_CERT_DIR REQUESTS_CA_BUNDLE CURL_CA_BUNDLE HTTP_PROXY HTTPS_PROXY ALL_PROXY NO_PROXY http_proxy \
  https_proxy all_proxy no_proxy
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null PATH=/usr/bin:/bin
export AWS_REGION=eu-central-1 AWS_DEFAULT_REGION=eu-central-1 AWS_PAGER=""
cd /

exec /usr/bin/env -i PATH=/usr/bin:/bin LANG=C.UTF-8 LC_ALL=C.UTF-8 MODE="$MODE" \
  ${AWS_CONTAINER_CREDENTIALS_FULL_URI:+AWS_CONTAINER_CREDENTIALS_FULL_URI="$AWS_CONTAINER_CREDENTIALS_FULL_URI"} \
  ${AWS_CONTAINER_CREDENTIALS_RELATIVE_URI:+AWS_CONTAINER_CREDENTIALS_RELATIVE_URI="$AWS_CONTAINER_CREDENTIALS_RELATIVE_URI"} \
  ${AWS_CONTAINER_AUTHORIZATION_TOKEN:+AWS_CONTAINER_AUTHORIZATION_TOKEN="$AWS_CONTAINER_AUTHORIZATION_TOKEN"} \
  ${AWS_CONTAINER_AUTHORIZATION_TOKEN_FILE:+AWS_CONTAINER_AUTHORIZATION_TOKEN_FILE="$AWS_CONTAINER_AUTHORIZATION_TOKEN_FILE"} \
  /usr/bin/python3 -I -W ignore - <<'PY'
import ctypes, fcntl, getpass, json, logging, os, re, shutil, stat, subprocess, sys, tempfile, uuid, warnings

warnings.simplefilter("ignore")
logging.disable(logging.CRITICAL)
LIBC = ctypes.CDLL(None, use_errno=True)
try:
    LIBC.prctl(4, 0, 0, 0, 0)  # PR_SET_DUMPABLE 0
except Exception:
    pass

MODE = os.environ.get("MODE", "")
KEY_ARG = os.environ.get("KEY_ARG", "")
ACCOUNT = "229251310592"
REGION = "eu-central-1"
PREFIX = "munaxa-nonprod"
KMS_KEY = "arn:aws:kms:eu-central-1:229251310592:key/45eda044-092a-4f31-9243-3f9548636e37"
IDENTITY = f"{PREFIX}/identity"
WORK = f"{PREFIX}/work-api"
ID_KEY = "IDENTITY_PRODUCT_CREDENTIAL_WORK"
WORK_KEY = "IDENTITY_PRODUCT_CREDENTIAL"
# The versions Testing pins (nonprod.tfvars secret_version_ids). A write builds on these only.
PINNED = {IDENTITY: "6619f4e2-acbd-4f97-b499-bb9aa0f306e1", WORK: "54859853-5a73-45af-be2d-f84ccb3bfc29"}
AWS_CANDIDATES = ["/usr/local/bin/aws", "/usr/bin/aws"]
AWS_REAL_PREFIX = "/usr/local/aws-cli/v2/"
ENDPOINTS = {"sts": f"https://sts.{REGION}.amazonaws.com",
             "secretsmanager": f"https://secretsmanager.{REGION}.amazonaws.com"}
PHASE = "preflight"
CLI_HOME = None
WRITTEN = []  # secrets this run has written (named in an ABORT after a successful earlier write)


def say(line):
    print(line, flush=True)


def cleanup():
    if CLI_HOME:
        shutil.rmtree(CLI_HOME, ignore_errors=True)


def stop(reason):
    say(f"ABORT {reason}")
    if WRITTEN:
        say("ABORT WRITTEN_EARLIER_IN_THIS_RUN " + " ".join(n.split("/")[-1] for n in WRITTEN))
    if PHASE == "write-sent" or WRITTEN:
        say("ABORT AFTER_WRITE_ATTEMPT: send these ABORT lines to Claude before doing anything else")
    else:
        say("NOTHING WRITTEN BY THIS STEP")
    cleanup()
    sys.exit(1)


def _quiet(kind, _error, _tb):
    try:
        stop(f"EXCEPTION {kind.__name__}")
    except SystemExit:
        pass


sys.excepthook = _quiet


def no_duplicates(pairs):
    seen = {}
    for k, v in pairs:
        if k in seen:
            raise ValueError("duplicate")
        seen[k] = v
    return seen


# ---- the AWS CLI, values only on pipes ----------------------------------------------------------
def find_cli():
    for path in AWS_CANDIDATES:
        if os.path.lexists(path):
            real = os.path.realpath(path)
            if not (real.startswith(AWS_REAL_PREFIX) or real == "/usr/bin/aws") or "/home/" in real:
                stop("AWS_CLI_UNEXPECTED_LOCATION")
            check = [path, real]
            parent = os.path.dirname(real)
            while parent not in ("", "/"):
                check.append(parent)
                parent = os.path.dirname(parent)
            if real.startswith(AWS_REAL_PREFIX):
                root = AWS_REAL_PREFIX + real[len(AWS_REAL_PREFIX):].split("/", 1)[0]

                def unreadable(_error):
                    stop("AWS_CLI_NOT_ROOT_OWNED")
                for top, dirs, files in os.walk(root, onerror=unreadable):
                    check.extend(os.path.join(top, n) for n in dirs + files)
            for p in check:
                st = os.lstat(p)
                if st.st_uid != 0 or (not stat.S_ISLNK(st.st_mode) and st.st_mode & 0o022):
                    stop("AWS_CLI_NOT_ROOT_OWNED")
            return path
    stop("AWS_CLI_MISSING")


def cli_env(home):
    env = {"PATH": "/usr/bin:/bin", "HOME": home, "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8",
           "AWS_CONFIG_FILE": "/dev/null", "AWS_SHARED_CREDENTIALS_FILE": "/dev/null",
           "AWS_REGION": REGION, "AWS_DEFAULT_REGION": REGION, "AWS_PAGER": "", "AWS_CLI_AUTO_PROMPT": "off",
           "AWS_RETRY_MODE": "standard", "AWS_MAX_ATTEMPTS": "3", "AWS_EC2_METADATA_DISABLED": "true",
           "AWS_CLI_FILE_ENCODING": "UTF-8"}
    for name in ("AWS_CONTAINER_CREDENTIALS_FULL_URI", "AWS_CONTAINER_CREDENTIALS_RELATIVE_URI",
                 "AWS_CONTAINER_AUTHORIZATION_TOKEN", "AWS_CONTAINER_AUTHORIZATION_TOKEN_FILE"):
        if os.environ.get(name):
            env[name] = os.environ[name]
    return env


def memfd():
    if hasattr(os, "memfd_create"):
        return os.memfd_create("work-credential-request", os.MFD_CLOEXEC)
    fd = LIBC.memfd_create(b"work-credential-request", 1)
    if fd < 0:
        stop("NO_MEMFD")
    return fd


def aws(service, operation, params, allow=()):
    """One AWS call. Returns (response, None), or (None, code) for an error code listed in allow."""
    cmd = [AWS, service, operation, "--cli-input-json", "file:///dev/stdin", "--output", "json",
           "--region", REGION, "--endpoint-url", ENDPOINTS[service], "--no-cli-pager", "--no-cli-auto-prompt",
           "--cli-connect-timeout", "10", "--cli-read-timeout", "30"]
    request = memfd()
    try:
        os.write(request, json.dumps(params).encode("utf-8"))
        os.lseek(request, 0, os.SEEK_SET)
        proc = subprocess.run(cmd, stdin=request, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                              env=ENV, cwd=CLI_HOME, timeout=300, close_fds=True)
    finally:
        os.close(request)
    if proc.returncode != 0:
        m = re.search(rb"An error occurred \(([A-Za-z0-9.]{1,64})\)", proc.stderr)
        code = m.group(1).decode("ascii") if m else f"cli_exit={proc.returncode}"
        del proc
        if code in allow:
            return None, code
        stop(f"AWS_ERROR {operation} {code}")
    try:
        out = json.loads(proc.stdout.decode("utf-8"))
    except ValueError:
        out = None
    del proc
    if not isinstance(out, dict):
        stop(f"AWS_OUTPUT_UNEXPECTED {operation}")
    return out, None


def call(service, operation, params):
    return aws(service, operation, params)[0]


# ---- Secrets Manager helpers --------------------------------------------------------------------
def describe(name, must_exist=True):
    meta, code = aws("secretsmanager", "describe-secret", {"SecretId": name}, allow=("ResourceNotFoundException",))
    if meta is None:
        if must_exist:
            stop(f"SECRET_MISSING {name}")
        return None
    if meta.get("Name") != name or not meta.get("ARN", "").startswith(f"arn:aws:secretsmanager:{REGION}:{ACCOUNT}:secret:{name}-"):
        stop(f"SECRET_ARN_OR_NAME_MISMATCH {name}")
    if meta.get("KmsKeyId") != KMS_KEY:
        stop(f"SECRET_KMS_KEY_MISMATCH {name}")
    if meta.get("DeletedDate") is not None:
        stop(f"SECRET_SCHEDULED_FOR_DELETION {name}")
    if meta.get("RotationEnabled"):
        stop(f"SECRET_HAS_ROTATION {name}")
    if meta.get("ReplicationStatus") or meta.get("PrimaryRegion") not in (None, REGION):
        stop(f"SECRET_IS_REPLICATED {name}")
    return meta


def versions(name):
    listed = call("secretsmanager", "list-secret-version-ids", {"SecretId": name, "IncludeDeprecated": True}).get("Versions", [])
    return {v.get("VersionId"): sorted(v.get("VersionStages", [])) for v in listed}


def state_of(name):
    """'empty' (no version), 'one' (exactly one version, AWSCURRENT), or 'many' (AWSCURRENT + others)."""
    vs = versions(name)
    if not vs:
        return "empty", None
    current = [v for v, s in vs.items() if "AWSCURRENT" in s]
    if len(current) != 1 or any("AWSPENDING" in s for s in vs.values()):
        stop(f"UNEXPECTED_LABELS {name}")
    return ("one" if len(vs) == 1 else "many"), current[0]


def read(name, version_id, keys):
    got = call("secretsmanager", "get-secret-value", {"SecretId": name, "VersionId": version_id})
    if got.get("Name") != name or got.get("VersionId") != version_id or "AWSCURRENT" not in got.get("VersionStages", []):
        stop(f"READ_RESPONSE_MISMATCH {name}")
    if not isinstance(got.get("SecretString"), str) or "SecretBinary" in got:
        stop(f"NOT_A_STRING {name}")
    text = got["SecretString"]
    del got
    try:
        value = json.loads(text, object_pairs_hook=no_duplicates)
    except ValueError:
        stop(f"NOT_VALID_JSON_OR_DUPLICATE_KEY {name}")
    if not isinstance(value, dict) or (keys is not None and sorted(value) != sorted(keys)) or not all(
            isinstance(v, str) and v for v in value.values()):
        stop(f"KEYS_UNEXPECTED {name}")
    return text, value


def write(name, value, expected_previous):
    """One new version; afterwards AWSCURRENT is exactly this value, the old current is AWSPREVIOUS."""
    global PHASE
    text = json.dumps(value, separators=(",", ":"), ensure_ascii=True)
    labels = state_of(name)
    if labels[1] != expected_previous:
        stop(f"LABELS_CHANGED_SINCE_PREFLIGHT {name}")
    token = str(uuid.uuid4())
    PHASE = "write-sent"
    say(f"writing         {name} new version {token}")
    out = call("secretsmanager", "put-secret-value", {"SecretId": name, "SecretString": text, "ClientRequestToken": token})
    if out.get("Name") != name or out.get("VersionId") != token or out.get("VersionStages") != ["AWSCURRENT"]:
        stop(f"WRITE_RESPONSE_UNEXPECTED {name}")
    back, _ = read(name, token, list(value))
    same = back == text
    del back, _, text
    if not same:
        stop(f"WRITTEN_VALUE_DIFFERS {name}")
    vs = versions(name)
    want = {token: ["AWSCURRENT"]}
    if expected_previous:
        want[expected_previous] = ["AWSPREVIOUS"]
    if {v: s for v, s in vs.items() if s} != want:
        stop(f"LABELS_UNEXPECTED_AFTER_WRITE {name}")
    WRITTEN.append(name)
    PHASE = "verified"
    return token


def ask(prompt, secret=False):
    """One line from the operator's terminal; hidden input for a secret. (Offline tests replace this.)"""
    try:
        if secret:
            with open("/dev/tty", "w") as out:
                return getpass.getpass(prompt, stream=out)
        with open("/dev/tty", "r") as tty:
            sys.stdout.write(prompt)
            sys.stdout.flush()
            return tty.readline().rstrip("\n")
    except (OSError, EOFError):
        stop("NO_TERMINAL")


def confirm(word, what):
    if ask(f"Type {word} and press Enter to {what} (anything else stops): ").strip() != word:
        stop("NOT_CONFIRMED")


def hidden(prompt):
    return ask(prompt, secret=True)


def visible(prompt):
    return ask(prompt).strip()


# ---- tooling: no AWS call yet -------------------------------------------------------------------
LOCK_PATH = "/tmp/work-product-credential.lock"
try:
    _lock = os.open(LOCK_PATH, os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW | os.O_CLOEXEC, 0o600)
    fcntl.flock(_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    stop("ANOTHER_RUN_IN_PROGRESS (one run at a time; wait for the other tab to finish)")
except OSError:
    stop("LOCK_UNAVAILABLE")
os.close(memfd())
AWS = find_cli()
if not (os.environ.get("AWS_CONTAINER_CREDENTIALS_FULL_URI") or os.environ.get("AWS_CONTAINER_CREDENTIALS_RELATIVE_URI")):
    stop("CLOUDSHELL_CREDENTIALS_MISSING")
CLI_HOME = tempfile.mkdtemp(prefix="work-credential-cli-")
ENV = cli_env(CLI_HOME)
ver = subprocess.run([AWS, "--version"], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                     env=ENV, cwd=CLI_HOME, timeout=60, close_fds=True)
version = ver.stdout.decode("ascii", "replace").split(" ")[0].strip()
if ver.returncode != 0 or not re.fullmatch(r"aws-cli/2\.[0-9]+\.[0-9]+", version):
    stop("AWS_CLI_NOT_VERSION_2")
say(f"mode            {MODE}")
say(f"aws_cli         {AWS} {version}")
who = call("sts", "get-caller-identity", {})
if who.get("Account") != ACCOUNT:
    stop("WRONG_ACCOUNT")
# Expected identity (report 2026-11-21-testing-readiness, file 03): root (the approved interim method
# until IAM Identity Center exists) or an IAM Identity Center session of the MunaxaEngineering
# permission set. Anything else (MunaxaReadOnly, MunaxaAdministrator, an IAM user, a GitHub OIDC
# role, another account's role) stops here, before any secret call. The session name (the Identity
# Center user name, possibly an e-mail address) is never printed.
CALLER = who.get("Arn", "")
if CALLER == f"arn:aws:iam::{ACCOUNT}:root":
    caller_shown = CALLER
else:
    m_sso = re.fullmatch(rf"arn:aws:sts::{ACCOUNT}:assumed-role/(AWSReservedSSO_MunaxaEngineering_[0-9a-f]{{16}})/[A-Za-z0-9+=,.@_-]{{1,64}}", CALLER)
    if not m_sso:
        stop("CALLER_NOT_ALLOWED (run as MunaxaEngineering through IAM Identity Center, or root)")
    caller_shown = f"arn:aws:sts::{ACCOUNT}:assumed-role/{m_sso.group(1)}/<session name not shown>"
say(f"caller          {caller_shown}")
say(f"account         {ACCOUNT}   region {REGION}")


CRED = re.compile(r"[A-Za-z0-9_-]{64}")


def check_bundle(name, b, key):
    """Every value a non-empty string; the credential key, when present, well formed and distinct."""
    if not b or not all(isinstance(v, str) and v for v in b.values()):
        stop(f"BUNDLE_NOT_AS_EXPECTED {name}")
    if key in b:
        if not CRED.fullmatch(b[key]):
            stop(f"CREDENTIAL_FORMAT {name}")
        if any(k != key and (b[key] in v or v in b[key]) for k, v in b.items()):
            stop(f"CREDENTIAL_REUSES_A_VALUE {name}")


def base_of(name, key):
    """(current version id, bundle) with the credential either absent on top of the pin (fresh) or
    present on top of the pin (written by an earlier run of this script)."""
    describe(name)
    state, current = state_of(name)
    if state == "empty":
        stop(f"BUNDLE_EMPTY {name}")
    _t, b = read(name, current, None)
    del _t
    check_bundle(name, b, key)
    if key not in b:
        if current != PINNED[name]:
            stop(f"BASE_NOT_PINNED_VERSION {name}")
    else:
        prev = [v for v, s in versions(name).items() if "AWSPREVIOUS" in s]
        if prev != [PINNED[name]]:
            stop(f"CREDENTIAL_NOT_ON_TOP_OF_PINNED_VERSION {name}")
    return current, b


id_current, id_bundle = base_of(IDENTITY, ID_KEY)
work_current, work_bundle = base_of(WORK, WORK_KEY)
say(f"identity        current {id_current}   credential {'present' if ID_KEY in id_bundle else 'absent'}")
say(f"work-api        current {work_current}   credential {'present' if WORK_KEY in work_bundle else 'absent'}")
if MODE == "status":
    both = ID_KEY in id_bundle and WORK_KEY in work_bundle
    say(f"match           {('yes' if id_bundle[ID_KEY] == work_bundle[WORK_KEY] else 'NO') if both else 'n/a'}")
    del id_bundle, work_bundle
    say("STATUS OK       nothing written")
    cleanup()
    sys.exit(0)

if WORK_KEY in work_bundle:
    if ID_KEY not in id_bundle or id_bundle[ID_KEY] != work_bundle[WORK_KEY]:
        stop("WORK_HAS_A_CREDENTIAL_IDENTITY_DOES_NOT_MATCH")
    del id_bundle, work_bundle
    cleanup()
    say("ALREADY DONE    both bundles hold the same credential")
    say(f"version_id      identity {id_current}   work-api {work_current}")
    say("SEND CLAUDE     the version_id line above, nothing else")
    sys.exit(0)

say("PREFLIGHT OK    nothing written yet")
confirm("ADD", "create Work's product credential in munaxa-nonprod/identity and munaxa-nonprod/work-api")
PHASE = "read"
import secrets as _secrets
if ID_KEY in id_bundle:
    value = id_bundle[ID_KEY]
    id_vid = id_current
    say("identity        already holds the credential (earlier run); reusing it")
else:
    value = _secrets.token_urlsafe(48)
    if not CRED.fullmatch(value):
        stop("GENERATED_VALUE_FORMAT")
    before = dict(id_bundle)
    id_bundle[ID_KEY] = value
    check_bundle(IDENTITY, id_bundle, ID_KEY)
    if {k: v for k, v in id_bundle.items() if k != ID_KEY} != before:
        stop("MERGE_SELF_CHECK_FAILED identity")
    del before
    id_vid = write(IDENTITY, id_bundle, id_current)
before = dict(work_bundle)
work_bundle[WORK_KEY] = value
check_bundle(WORK, work_bundle, WORK_KEY)
if {k: v for k, v in work_bundle.items() if k != WORK_KEY} != before:
    stop("MERGE_SELF_CHECK_FAILED work-api")
work_vid = write(WORK, work_bundle, work_current)
del value, id_bundle, work_bundle, before
cleanup()
say("ADDED VERIFIED")
say(f"version_id      identity {id_vid}   work-api {work_vid}")
say("SEND CLAUDE     the version_id line above, nothing else")
sys.exit(0)
PY
