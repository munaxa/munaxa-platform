#!/usr/bin/env bash
# Munaxa School in Testing (nonprod): put the Google service account key that sends School's push
# notifications (munaxa-school#79, FCM_SERVICE_ACCOUNT_JSON; infra/aws/stack/school-push.tf) into
# munaxa-nonprod/school-api INSIDE AWS, so the key never passes through Claude, a chat, a repository,
# a CI runner or a laptop beyond the browser that downloaded it. Adapted from work-fcm-secret.sh
# (same custody rules).
#
# Owner ask 26 Dec 2026: School announcements and messages like Work's, with phone notifications.
# The School apps have their OWN Firebase project (owner 26 Dec: not Work's munaxa-work), so a
# School key can never reach Work phones; this script refuses a key from munaxa-work. The key belongs to a
# DEDICATED service account (munaxa-school-push) holding only "Firebase Cloud Messaging API Admin",
# never the default firebase-adminsdk account; this script refuses the default account.
#
# Run it ONLY as the owner, in AWS CloudShell, eu-central-1, account 229251310592, after uploading
# the downloaded key file with CloudShell's Actions > Upload file:
#     /bin/bash -p ./school-fcm-secret.sh add-key <uploaded-file.json>
# Never `source` it, never paste its body, never run it in a Claude session or a CI runner.
#
# Modes:
#   add-key FILE        One new school-api version that adds FCM_SERVICE_ACCOUNT_JSON, read from FILE
#                       (a regular file in the CloudShell home directory). The operator types ADD
#                       first. Refused when the key is already there or the file is not a key of a
#                       dedicated service account. After the write is verified, FILE is overwritten
#                       and deleted.
#   replace-key FILE    Rotation: the same, changing only that key. The operator types REPLACE.
#   status              Versions, labels and optional key names only; never a value.
#
# In every writing mode every other key is carried over byte for byte, checked before and after the
# write. The running School tasks keep reading their pinned version (secret_version_ids.school-api)
# until a reviewed Testing PR names the new one and sets school_push_notifications = true.
#
# Guarantees: values only on the AWS CLI's stdin and pipes, never argv, environment or output;
# ABORT lines carry at most an AWS error code; one PutSecretValue with a fresh ClientRequestToken,
# then a read-back of the value and the labels; one run at a time through /tmp/school-fcm-secret.lock.
if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
  echo "ABORT SOURCED (run it as: /bin/bash -p ./school-fcm-secret.sh <mode>)"
  return 1
fi
set -euo pipefail
set +x
umask 077
ulimit -c 0 # no core file can ever hold a value
MODE=${1:-}
KEY_FILE=""
case "$MODE" in
  status) [[ $# -eq 1 ]] || { echo "ABORT USAGE add-key FILE|replace-key FILE|status"; exit 2; } ;;
  add-key|replace-key) [[ $# -eq 2 ]] || { echo "ABORT USAGE add-key FILE|replace-key FILE|status"; exit 2; }
    KEY_FILE=$(/usr/bin/realpath -e -- "$2" 2>/dev/null) || { echo "ABORT KEY_FILE_NOT_FOUND"; exit 2; } ;;
  *) echo "ABORT USAGE add-key FILE|replace-key FILE|status"; exit 2 ;;
esac
unset TMPDIR PYTHONPATH PYTHONHOME PYTHONSTARTUP PYTHONINSPECT PYTHONWARNINGS AWS_PROFILE AWS_ENDPOINT_URL \
  AWS_ENDPOINT_URL_SECRETS_MANAGER AWS_ENDPOINT_URL_STS AWS_ENDPOINT_URL_RDS AWS_CA_BUNDLE AWS_ACCESS_KEY_ID \
  AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN LD_PRELOAD LD_LIBRARY_PATH OPENSSL_CONF SSL_CERT_FILE \
  SSL_CERT_DIR REQUESTS_CA_BUNDLE CURL_CA_BUNDLE HTTP_PROXY HTTPS_PROXY ALL_PROXY NO_PROXY http_proxy \
  https_proxy all_proxy no_proxy
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null PATH=/usr/bin:/bin
export AWS_REGION=eu-central-1 AWS_DEFAULT_REGION=eu-central-1 AWS_PAGER=""
cd /

exec /usr/bin/env -i PATH=/usr/bin:/bin LANG=C.UTF-8 LC_ALL=C.UTF-8 MODE="$MODE" KEY_FILE="$KEY_FILE" \
  ${AWS_CONTAINER_CREDENTIALS_FULL_URI:+AWS_CONTAINER_CREDENTIALS_FULL_URI="$AWS_CONTAINER_CREDENTIALS_FULL_URI"} \
  ${AWS_CONTAINER_CREDENTIALS_RELATIVE_URI:+AWS_CONTAINER_CREDENTIALS_RELATIVE_URI="$AWS_CONTAINER_CREDENTIALS_RELATIVE_URI"} \
  ${AWS_CONTAINER_AUTHORIZATION_TOKEN:+AWS_CONTAINER_AUTHORIZATION_TOKEN="$AWS_CONTAINER_AUTHORIZATION_TOKEN"} \
  ${AWS_CONTAINER_AUTHORIZATION_TOKEN_FILE:+AWS_CONTAINER_AUTHORIZATION_TOKEN_FILE="$AWS_CONTAINER_AUTHORIZATION_TOKEN_FILE"} \
  /usr/bin/python3 -I -W ignore - <<'PY'
import ctypes, fcntl, getpass, json, logging, os, re, shlex, shutil, stat, subprocess, sys, tempfile, uuid, warnings

warnings.simplefilter("ignore")
logging.disable(logging.CRITICAL)
LIBC = ctypes.CDLL(None, use_errno=True)
try:
    LIBC.prctl(4, 0, 0, 0, 0)  # PR_SET_DUMPABLE 0
except Exception:
    pass

MODE = os.environ.get("MODE", "")
KEY_FILE = os.environ.get("KEY_FILE", "")
ACCOUNT = "229251310592"
REGION = "eu-central-1"
PREFIX = "munaxa-nonprod"
KMS_KEY = "arn:aws:kms:eu-central-1:229251310592:key/45eda044-092a-4f31-9243-3f9548636e37"
BUNDLE = f"{PREFIX}/school-api"
# data.tf local.secret_keys["school-api"]: the base keys (IDENTITY_SIGN_IN_CLIENT_SECRETS since
# school_identity_sign_in is set, 26 Nov) and the push key when school_push_notifications is set.
BASE_KEYS = ["DATABASE_URL", "JWT_ACCESS_SECRET", "JWT_REFRESH_SECRET", "CONTROL_PLANE_TOKEN",
             "RESEND_API_KEY", "IDENTITY_SIGN_IN_CLIENT_SECRETS"]
# School skips mail in Testing, so this one value is empty on purpose (nonprod.tfvars).
MAY_BE_EMPTY = ["RESEND_API_KEY"]
FCM_KEY = "FCM_SERVICE_ACCOUNT_JSON"
OPTIONAL_KEYS = [FCM_KEY]
TARGETS = [FCM_KEY]
# The school-api version a write builds on (the Testing pin, nonprod.tfvars
# secret_version_ids.school-api). If AWSCURRENT is anything else, values nobody reviewed would be
# carried forward. Update this constant together with the pin before the next run.
EXPECTED_BASE = "98f608eb-3f50-4ed8-b01c-73bc96b0247a"
MAX_KEY_FILE_BYTES = 16384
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
    # The uploaded key is only deleted after a verified write; say so when a run stops before it.
    if KEY_FILE and os.path.isfile(KEY_FILE) and not os.path.islink(KEY_FILE):
        say("KEY_FILE_STILL_IN_HOME delete it now with: rm " + shlex.quote(os.path.basename(KEY_FILE)))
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
        return os.memfd_create("school-fcm-request", os.MFD_CLOEXEC)
    fd = LIBC.memfd_create(b"school-fcm-request", 1)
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


# ---- value rules -------------------------------------------------------------------------------
def fcm_value_problem(v):
    """A Google service account key, as compact JSON: type service_account, a project id, a
    dedicated account's email (never the default firebase-adminsdk one) and a PEM private key."""
    try:
        key = json.loads(v, object_pairs_hook=no_duplicates)
    except ValueError:
        return "KEY_FILE_NOT_JSON"
    if not isinstance(key, dict) or key.get("type") != "service_account":
        return "NOT_A_SERVICE_ACCOUNT_KEY"
    project, email, pem = key.get("project_id"), key.get("client_email"), key.get("private_key")
    if not (isinstance(project, str) and re.fullmatch(r"[a-z][a-z0-9-]{4,28}[a-z0-9]", project)):
        return "PROJECT_ID_FORMAT"
    if not (isinstance(email, str) and re.fullmatch(r"[a-z0-9-]{6,30}@[a-z0-9-]+\.iam\.gserviceaccount\.com", email)):
        return "CLIENT_EMAIL_FORMAT"
    if project == "munaxa-work" or not email.endswith(f"@{project}.iam.gserviceaccount.com"):
        return "NOT_THE_SCHOOL_FIREBASE_PROJECT (use the key of the School project, not munaxa-work)"
    if email.startswith("firebase-adminsdk-"):
        return "DEFAULT_FIREBASE_ADMIN_ACCOUNT (create a dedicated account with only Firebase Cloud Messaging API Admin)"
    if not (isinstance(pem, str) and pem.startswith("-----BEGIN PRIVATE KEY-----") and pem.rstrip().endswith("-----END PRIVATE KEY-----")):
        return "PRIVATE_KEY_FORMAT"
    return None


def bundle_problem(b):
    """The current bundle: the base keys, plus the push key or not, every value a non-empty string,
    the push key well formed and all values distinct."""
    extra = sorted(set(b) - set(BASE_KEYS))
    if not set(BASE_KEYS) <= set(b) or any(k not in OPTIONAL_KEYS for k in extra):
        return "KEYS"
    if not all(isinstance(v, str) and (v or k in MAY_BE_EMPTY) for k, v in b.items()):
        return "EMPTY_VALUE"
    if not b["DATABASE_URL"].startswith("postgresql://"):
        return "URLS"
    for k in extra:
        if fcm_value_problem(b[k]):
            return k
    values = [v for v in b.values() if v]
    if len(set(values)) != len(values):
        return "VALUES_NOT_DISTINCT"
    return None


def read_key_file():
    """The uploaded key, compacted; the file must be a small regular file in a home directory."""
    if not KEY_FILE.startswith("/home/") or os.path.islink(KEY_FILE):
        stop("KEY_FILE_NOT_IN_HOME")
    st = os.lstat(KEY_FILE)
    if not stat.S_ISREG(st.st_mode) or st.st_size == 0 or st.st_size > MAX_KEY_FILE_BYTES:
        stop("KEY_FILE_NOT_A_SMALL_REGULAR_FILE")
    with open(KEY_FILE, "r", encoding="utf-8") as f:
        text = f.read()
    try:
        value = json.loads(text, object_pairs_hook=no_duplicates)
    except ValueError:
        stop("KEY_FILE_NOT_JSON")
    del text
    return json.dumps(value, separators=(",", ":"), ensure_ascii=True)


def shred_key_file():
    """After the verified write: overwrite the uploaded file, then delete it."""
    try:
        size = os.lstat(KEY_FILE).st_size
        with open(KEY_FILE, "r+b") as f:
            f.write(b"\0" * size)
            f.flush()
            os.fsync(f.fileno())
        os.remove(KEY_FILE)
        return True
    except OSError:
        return False


def reuses(new, bundle, key):
    """A key that is (or is inside) another secret the bundle holds is a copy-paste mistake."""
    # An empty value (RESEND_API_KEY in Testing) is inside every string, so it is left out.
    return any(k != key and v and (new == v or new in v or v in new) for k, v in bundle.items())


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
            isinstance(v, str) and (v or k in MAY_BE_EMPTY) for k, v in value.items()):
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
LOCK_PATH = "/tmp/school-fcm-secret.lock"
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
CLI_HOME = tempfile.mkdtemp(prefix="school-fcm-cli-")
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

describe(BUNDLE)
state, current = state_of(BUNDLE)
say(f"bundle          {BUNDLE}: {state}{(' current ' + current) if current else ''}")
# ---- status ------------------------------------------------------------------------------------
if MODE == "status" and state == "empty":
    say("STATUS OK       nothing written (the bundle holds no version)")
    cleanup()
    sys.exit(0)
if state == "empty":
    stop("BUNDLE_EMPTY")
if MODE == "status":
    _t, b = read(BUNDLE, current, None)
    present = [k for k in OPTIONAL_KEYS if k in b]
    problem = bundle_problem(b)
    del _t, b
    say(f"optional_keys   {' '.join(present) if present else 'none'}")
    say(f"bundle_check    {'ok' if not problem else 'NOT_AS_EXPECTED ' + problem}")
    say("STATUS OK       nothing written")
    cleanup()
    sys.exit(0)

# ---- add-key / replace-key: one school-api version, the push key added or changed ----------------
WORD = {"add-key": "ADD", "replace-key": "REPLACE"}[MODE]
ADDING = MODE == "add-key"
if current != EXPECTED_BASE:
    stop("BASE_NOT_PINNED_VERSION (AWSCURRENT is not the version Testing pins)")
new = read_key_file()
bad = fcm_value_problem(new)
if bad:
    stop(bad)
say("PREFLIGHT OK    nothing written yet")
confirm(WORD, {"ADD": f"add {FCM_KEY} in {BUNDLE}", "REPLACE": f"replace {FCM_KEY} in {BUNDLE}"}[WORD])
PHASE = "read"
_t, bundle = read(BUNDLE, current, None)
del _t
problem = bundle_problem(bundle)
if problem:
    stop(f"CURRENT_BUNDLE_NOT_AS_EXPECTED {problem}")
if ADDING and FCM_KEY in bundle:
    stop(f"KEY_ALREADY_PRESENT {FCM_KEY} (use replace-key to rotate it)")
if not ADDING and FCM_KEY not in bundle:
    stop("KEY_NOT_PRESENT (use add-key)")
if not ADDING and new == bundle[FCM_KEY]:
    stop("SAME_VALUE")
if reuses(new, bundle, FCM_KEY):
    stop(f"VALUE_REUSES_ANOTHER_SECRET [{FCM_KEY}]")
before = {k: v for k, v in bundle.items() if k != FCM_KEY}
bundle[FCM_KEY] = new
del new
if bundle_problem(bundle) or {k: v for k, v in bundle.items() if k != FCM_KEY} != before:
    stop("MERGE_SELF_CHECK_FAILED")
vid = write(BUNDLE, bundle, current)
keys_now = sorted(k for k in OPTIONAL_KEYS if k in bundle)
del bundle, before
shredded = shred_key_file()
cleanup()
say({"ADD": "ADDED", "REPLACE": "REPLACED"}[WORD] + " VERIFIED")
say(f"version_id      school-api {vid}   (AWSCURRENT; {current} is AWSPREVIOUS)")
say(f"changed_key     {FCM_KEY}")
say(f"optional_keys   {' '.join(keys_now)}")
say(f"key_file        {'overwritten and deleted' if shredded else 'NOT DELETED: delete it now with rm'}")
say("SEND CLAUDE     the version_id and changed_key lines above, nothing else")
sys.exit(0)
PY
