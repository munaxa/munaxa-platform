#!/usr/bin/env bash
# Munaxa Identity in Testing (nonprod): put the Resend API key that sends password reset email
# (munaxa-identity docs/runbooks/password-recovery.md, IDENTITY_EMAIL_TRANSPORT=resend) into
# munaxa-nonprod/identity INSIDE AWS, so the key never passes through Claude, a chat, a repository,
# a CI runner or a laptop. Keys: infra/aws/stack/data.tf local.identity_secret_keys (the Resend key
# is listed when identity_email_config is set, infra/aws/stack/identity-email.tf). Adapted from
# identity-sso-secrets.sh (same custody rules).
#
# Owner decision 29 Nov 2026 (decision card, 11:49 UTC): Identity reuses the Resend key Docs
# Testing already sends with (MAIL_RESEND_API_KEY in munaxa-nonprod/docs-api), so the key is copied
# inside this process from the Docs version Testing pins; nobody types or sees it.
#
# Run it ONLY as the owner, in AWS CloudShell, eu-central-1, account 229251310592:
#     /bin/bash -p ./identity-resend-secret.sh <mode>
# Never `source` it, never paste its body, never run it in a Claude session or a CI runner.
#
# Modes:
#   copy-from-docs      One new identity version that adds IDENTITY_EMAIL_RESEND_API_KEY with the
#                       value of MAIL_RESEND_API_KEY in the pinned docs-api version (DOCS_PINNED).
#                       The operator types COPY first. Refused when the key is already there or the
#                       Docs value is not a Resend key (for example the pending placeholder).
#   add-key             The same, with a key typed through hidden input (a separate key later).
#                       The operator types ADD first.
#   replace-key         Rotation: one new version where only that key changes, typed through
#                       hidden input. The operator types REPLACE first.
#   status              Reads the current identity version inside this process (one
#                       GetSecretValue); prints versions, labels and optional key names only.
#
# In every writing mode every other key (the base keys, MFA_ENCRYPTION_KEYS and any company sign-in
# client secret) is carried over byte for byte, checked before and after the write. The docs-api
# secret is only read, never written. The running Identity tasks keep reading their pinned version
# (secret_version_ids.identity) until a reviewed Testing PR names the new one.
#
# Guarantees: values only on the AWS CLI's stdin and pipes, never argv, environment, files or
# output; a typed key only through hidden terminal input; ABORT lines carry at most an AWS error
# code; one PutSecretValue with a fresh ClientRequestToken, then a read-back of the value and the
# labels; one run at a time through /tmp/identity-resend-secret.lock. Nothing is ever deleted.
if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
  echo "ABORT SOURCED (run it as: /bin/bash -p ./identity-resend-secret.sh <mode>)"
  return 1
fi
set -euo pipefail
set +x
umask 077
ulimit -c 0 # no core file can ever hold a value
MODE=${1:-}
KEY_ARG=IDENTITY_EMAIL_RESEND_API_KEY
case "$MODE" in
  status|copy-from-docs|add-key|replace-key) [[ $# -eq 1 ]] || { echo "ABORT USAGE copy-from-docs|add-key|replace-key|status"; exit 2; } ;;
  *) echo "ABORT USAGE copy-from-docs|add-key|replace-key|status"; exit 2 ;;
esac
unset TMPDIR PYTHONPATH PYTHONHOME PYTHONSTARTUP PYTHONINSPECT PYTHONWARNINGS AWS_PROFILE AWS_ENDPOINT_URL \
  AWS_ENDPOINT_URL_SECRETS_MANAGER AWS_ENDPOINT_URL_STS AWS_ENDPOINT_URL_RDS AWS_CA_BUNDLE AWS_ACCESS_KEY_ID \
  AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN LD_PRELOAD LD_LIBRARY_PATH OPENSSL_CONF SSL_CERT_FILE \
  SSL_CERT_DIR REQUESTS_CA_BUNDLE CURL_CA_BUNDLE HTTP_PROXY HTTPS_PROXY ALL_PROXY NO_PROXY http_proxy \
  https_proxy all_proxy no_proxy
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null PATH=/usr/bin:/bin
export AWS_REGION=eu-central-1 AWS_DEFAULT_REGION=eu-central-1 AWS_PAGER=""
cd /

exec /usr/bin/env -i PATH=/usr/bin:/bin LANG=C.UTF-8 LC_ALL=C.UTF-8 MODE="$MODE" KEY_ARG="$KEY_ARG" \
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
TARGETS = [KEY_ARG]  # always IDENTITY_EMAIL_RESEND_API_KEY (bash sets it)
ACCOUNT = "229251310592"
REGION = "eu-central-1"
PREFIX = "munaxa-nonprod"
KMS_KEY = "arn:aws:kms:eu-central-1:229251310592:key/45eda044-092a-4f31-9243-3f9548636e37"
BUNDLE = f"{PREFIX}/identity"
# data.tf local.identity_secret_keys: the base keys, MFA_ENCRYPTION_KEYS (Testing has
# identity_security_config, stage C), one key per configured company sign-in provider, and the
# Resend key when identity_email_config is set.
BASE_KEYS = ["DATABASE_URL", "IDENTITY_SIGNING_PRIVATE_KEY", "IDENTITY_SIGNING_SECRET", "REDIS_URL",
             "REDIS_PASSWORD", "MFA_ENCRYPTION_KEYS"]
SSO_KEYS = ["IDENTITY_SSO_MICROSOFT_CLIENT_SECRET", "IDENTITY_SSO_GOOGLE_CLIENT_SECRET"]
RESEND_KEY = "IDENTITY_EMAIL_RESEND_API_KEY"
OPTIONAL_KEYS = SSO_KEYS + [RESEND_KEY]
# The Docs bundle and the version Testing pins for it (nonprod.tfvars secret_version_ids.docs-api).
# copy-from-docs reads MAIL_RESEND_API_KEY from exactly this version, never from a newer one.
DOCS_BUNDLE = f"{PREFIX}/docs-api"
DOCS_PINNED = "43690bf5-5c66-4e83-8b21-9263f523816c"
DOCS_KEY = "MAIL_RESEND_API_KEY"
# The identity version a write builds on (the Testing pin): 6619f4e2 = 3a9814de (company sign-in client secrets
# identity-sso-secrets.sh) plus the Resend key (add-key, 29 Nov 12:33 UTC). A write builds on it only;
# if AWSCURRENT is anything else, values nobody reviewed would be carried forward. Update this
# constant together with the pin before the next run.
EXPECTED_BASE = "6619f4e2-acbd-4f97-b499-bb9aa0f306e1"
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
        return os.memfd_create("identity-resend-request", os.MFD_CLOEXEC)
    fd = LIBC.memfd_create(b"identity-resend-request", 1)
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
GUID = re.compile(r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")


def sso_value_problem(key, v):
    """Shape of a provider client secret. Entra: the Value column of a client secret (about 40
    characters of letters, digits and ~ . _ -), never the Secret ID (a GUID). Google: GOCSPX-..."""
    if key == "IDENTITY_SSO_MICROSOFT_CLIENT_SECRET":
        if GUID.fullmatch(v):
            return "LOOKS_LIKE_SECRET_ID (copy the Value column, not Secret ID)"
        if v.startswith("GOCSPX-"):
            return "LOOKS_LIKE_GOOGLE_SECRET (this prompt is for the Microsoft Value)"
        if not re.fullmatch(r"[A-Za-z0-9~._-]{30,64}", v):
            return "MICROSOFT_SECRET_FORMAT"
        return None
    if not re.fullmatch(r"GOCSPX-[A-Za-z0-9_-]{20,64}", v):
        return "GOOGLE_SECRET_FORMAT (expected GOCSPX-...)"
    return None


def resend_value_problem(v):
    """Identity's own rule (IDENTITY_EMAIL_RESEND_API_KEY): re_ then at least 16 printable ASCII
    characters without spaces. The Docs pending placeholder (pending-resend-key-...) fails it."""
    if not re.fullmatch(r"re_[\x21-\x7e]{16,256}", v):
        return "RESEND_KEY_FORMAT (expected re_...)"
    return None


def value_problem(key, v):
    return resend_value_problem(v) if key == RESEND_KEY else sso_value_problem(key, v)


def bundle_problem(b):
    """The current bundle: the base keys, plus zero or more known optional keys (company sign-in,
    Resend), every value a non-empty string, optional values well formed and all values distinct."""
    extra = sorted(set(b) - set(BASE_KEYS))
    if not set(BASE_KEYS) <= set(b) or any(k not in OPTIONAL_KEYS for k in extra):
        return "KEYS"
    if not all(isinstance(v, str) and v for v in b.values()):
        return "EMPTY_VALUE"
    if not b["DATABASE_URL"].startswith("postgresql://") or not b["REDIS_URL"].startswith(("redis://", "rediss://")):
        return "URLS"
    for k in extra:
        if value_problem(k, b[k]):
            return k
    values = list(b.values())
    if len(set(values)) != len(values):
        return "VALUES_NOT_DISTINCT"
    return None


def reuses(new, bundle, key):
    """A key that is (or is inside) another secret the bundle holds is a copy-paste mistake."""
    return any(k != key and (new == v or new in v or v in new) for k, v in bundle.items())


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


def read_docs_resend_key():
    """MAIL_RESEND_API_KEY from the pinned docs-api version, inside this process only."""
    describe(DOCS_BUNDLE)
    if DOCS_PINNED not in versions(DOCS_BUNDLE):
        stop("DOCS_PINNED_VERSION_MISSING")
    got = call("secretsmanager", "get-secret-value", {"SecretId": DOCS_BUNDLE, "VersionId": DOCS_PINNED})
    if got.get("Name") != DOCS_BUNDLE or got.get("VersionId") != DOCS_PINNED:
        stop("READ_RESPONSE_MISMATCH docs-api")
    if not isinstance(got.get("SecretString"), str) or "SecretBinary" in got:
        stop("NOT_A_STRING docs-api")
    text = got["SecretString"]
    del got
    try:
        value = json.loads(text, object_pairs_hook=no_duplicates)
    except ValueError:
        stop("NOT_VALID_JSON_OR_DUPLICATE_KEY docs-api")
    del text
    if not isinstance(value, dict) or not isinstance(value.get(DOCS_KEY), str):
        stop("DOCS_KEY_MISSING")
    key = value[DOCS_KEY].strip()
    del value
    if resend_value_problem(key):
        stop("DOCS_VALUE_IS_NOT_A_RESEND_KEY (Docs still holds the placeholder, or another value)")
    return key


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
LOCK_PATH = "/tmp/identity-resend-secret.lock"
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
CLI_HOME = tempfile.mkdtemp(prefix="identity-resend-cli-")
ENV = cli_env(CLI_HOME)
ver = subprocess.run([AWS, "--version"], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                     env=ENV, cwd=CLI_HOME, timeout=60, close_fds=True)
version = ver.stdout.decode("ascii", "replace").split(" ")[0].strip()
if ver.returncode != 0 or not re.fullmatch(r"aws-cli/2\.[0-9]+\.[0-9]+", version):
    stop("AWS_CLI_NOT_VERSION_2")
say(f"mode            {MODE}{(' ' + KEY_ARG) if KEY_ARG else ''}")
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

# ---- add-key / replace-key: one identity version, one key added or changed ----------------------
WORD = {"copy-from-docs": "COPY", "add-key": "ADD", "replace-key": "REPLACE"}[MODE]
ADDING = MODE in ("copy-from-docs", "add-key")
if current != EXPECTED_BASE:
    stop("BASE_NOT_PINNED_VERSION (AWSCURRENT is not the version Testing pins)")
say("PREFLIGHT OK    nothing written yet")
confirm(WORD, {"COPY": f"copy {DOCS_KEY} from {DOCS_BUNDLE} {DOCS_PINNED} into {BUNDLE} as {RESEND_KEY}",
               "ADD": f"add {RESEND_KEY} in {BUNDLE}", "REPLACE": f"replace {RESEND_KEY} in {BUNDLE}"}[WORD])
PHASE = "read"
_t, bundle = read(BUNDLE, current, None)
del _t
problem = bundle_problem(bundle)
if problem:
    stop(f"CURRENT_BUNDLE_NOT_AS_EXPECTED {problem}")
if len(set(TARGETS)) != len(TARGETS) or TARGETS != [RESEND_KEY] or (MODE == "replace-key" and len(TARGETS) != 1):
    stop("KEYS_ARGUMENT")
for key in TARGETS:
    if ADDING and key in bundle:
        stop(f"KEY_ALREADY_PRESENT {key} (use replace-key to rotate it)")
    if MODE == "replace-key" and key not in bundle:
        stop("KEY_NOT_PRESENT (use add-key)")
before = {k: v for k, v in bundle.items() if k not in TARGETS}
for key in TARGETS:
    if MODE == "copy-from-docs":
        new = read_docs_resend_key()
    else:
        new = hidden(f"{key} (hidden, paste and press Enter): ").strip()
    bad = resend_value_problem(new)
    if bad:
        stop(f"{bad} [{key}]")
    if MODE == "replace-key" and new == bundle[key]:
        stop("SAME_VALUE")
    if reuses(new, bundle, key):
        stop(f"VALUE_REUSES_ANOTHER_SECRET [{key}]")
    bundle[key] = new
    del new
if bundle_problem(bundle) or {k: v for k, v in bundle.items() if k not in TARGETS} != before:
    stop("MERGE_SELF_CHECK_FAILED")
vid = write(BUNDLE, bundle, current)
keys_now = sorted(k for k in OPTIONAL_KEYS if k in bundle)
del bundle, before
cleanup()
say({"COPY": "COPIED", "ADD": "ADDED", "REPLACE": "REPLACED"}[WORD] + " VERIFIED")
say(f"version_id      identity {vid}   (AWSCURRENT; {current} is AWSPREVIOUS)")
say(f"changed_key     {' '.join(TARGETS)}")
say(f"optional_keys   {' '.join(keys_now)}")
say("SEND CLAUDE     the version_id and changed_key lines above, nothing else")
sys.exit(0)
PY
