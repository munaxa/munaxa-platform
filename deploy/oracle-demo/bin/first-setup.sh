#!/usr/bin/env bash
# Sets up the whole demo on a fresh server, in order, and can be run again: every step is
# idempotent, so a second run after a failure carries on where the first stopped.
#
#   sudo DEMO_HOME=/srv/munaxa-demo bin/first-setup.sh
#
# Needs the images loaded first (bin/fetch-images.sh). Prints no secret: the owner's password is in
# $DEMO_HOME/secrets/generated.env (OWNER_PASSWORD), readable by root only.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config/demo.conf
. "$here/config/demo.conf"
DEMO_HOME="${DEMO_HOME_OVERRIDE:-$DEMO_HOME}"
export DEMO_HOME_OVERRIDE="$DEMO_HOME"
secrets="$DEMO_HOME/secrets"
demo() { "$here/bin/demo.sh" "$@"; }
step() { printf '\n== %s\n' "$*"; }

# Remembers a value the later steps and make-env.sh need (an id, a Control credential).
remember() {
  local name="$1" value="$2"
  [ -n "$value" ] || { echo "first-setup: no value for $name" >&2; exit 1; }
  touch "$secrets/state.env" && chmod 600 "$secrets/state.env"
  grep -v "^$name=" "$secrets/state.env" >"$secrets/state.env.new" || true
  printf '%s=%s\n' "$name" "$value" >>"$secrets/state.env.new"
  mv "$secrets/state.env.new" "$secrets/state.env"
}
recall() { (set +u; . "$secrets/state.env"; eval "printf '%s' \"\${$1:-}\""); }
generated() { (set +u; . "$secrets/generated.env"; eval "printf '%s' \"\${$1:-}\""); }

wait_healthy() {
  local service="$1" tries=60
  until [ "$(docker inspect -f '{{.State.Health.Status}}' "munaxa-demo-$service-1" 2>/dev/null)" = healthy ]; do
    tries=$((tries - 1))
    [ "$tries" -gt 0 ] || { echo "first-setup: $service did not become healthy" >&2; demo logs --tail 50 "$service" >&2; exit 1; }
    sleep 5
  done
}

step "Folders (each data folder owned by the account its container runs as)"
mkdir -p "$DEMO_HOME"/{secrets,ca,tools} "$DEMO_HOME"/data/{postgres,files,mail,caddy,clamav}
chmod 700 "$secrets"
chown 70:70 "$DEMO_HOME/data/postgres"
chown 1000:1000 "$DEMO_HOME/data/files" "$DEMO_HOME/data/mail"
chown 101:102 "$DEMO_HOME/data/clamav"

step "Settings and secrets"
"$here/bin/make-env.sh"

step "Database server, then the products' databases and roles"
demo up -d postgres
wait_healthy postgres
demo run --rm db-admin

step "File storage: one bucket and one key per product"
demo up -d files

"$here/bin/files-admin.sh"

step "Front door, and its certificate authority for the products to trust"
demo up -d front-door
root="$DEMO_HOME/data/caddy/caddy/pki/authorities/local/root.crt"
for _ in $(seq 30); do [ -s "$root" ] && break; sleep 2; done
[ -s "$root" ] || { echo "first-setup: the front door made no certificate authority" >&2; exit 1; }
install -m 644 "$root" "$DEMO_HOME/ca/root.crt"

step "Database migrations"
for job in identity-migrate control-migrate work-migrate school-migrate docs-migrate; do
  demo run --rm "$job"
done

step "Identity, and the owner's account in $ORGANISATION_SLUG"
demo up -d identity-cache mailpit mail-relay identity
bootstrap() { demo run --rm -T identity-bootstrap node scripts/bootstrap-account.mjs "$@"; }
out="$(bootstrap --organisation "$ORGANISATION_SLUG" --organisation-name "$ORGANISATION_NAME")"
remember ORGANISATION_ID "$(printf '%s\n' "$out" | awk '$1 == "organisation" { print $2; exit }')"
remember OWNER_SUB "$(printf '%s\n' "$out" | awk '$1 == "sub" { print $2; exit }')"
org="$(recall ORGANISATION_ID)"

step "Roles: Control operator for the owner, Work roles for the owner"
demo run --rm -T identity-bootstrap node scripts/seed-control-roles.mjs --organisation "$ORGANISATION_SLUG"
demo run --rm -T identity-bootstrap node scripts/seed-work-roles.mjs --organisation "$ORGANISATION_SLUG"
for role in control-operator-admin work-org-admin work-hr-admin work-hr-officer work-payroll-admin \
  work-payroll-approver work-salary-viewer work-manager work-employee; do
  bootstrap --organisation "$ORGANISATION_SLUG" --role "$role" >/dev/null
done

step "The Work demo loader's own account (work-org-admin, synthetic .test address)"
out="$(IDENTITY_OWNER_EMAIL="$LOADER_EMAIL" IDENTITY_OWNER_PASSWORD="$(generated LOADER_PASSWORD)" \
  demo run --rm -T -e IDENTITY_OWNER_EMAIL -e IDENTITY_OWNER_PASSWORD identity-bootstrap \
  node scripts/bootstrap-account.mjs --organisation "$ORGANISATION_SLUG" --role work-org-admin)"
remember LOADER_SUB "$(printf '%s\n' "$out" | awk '$1 == "sub" { print $2; exit }')"

step "Work: the company's Work space, with the loader as its first member"
work_bootstrap() {
  demo run --rm -T work-migrate node ../../scripts/bootstrap-tenant.mjs \
    --platform-user-id "$(recall LOADER_SUB)" --platform-tenant-id "$org" \
    --confirm-organisation="$org" --issuer "https://$ID_HOST" --allow-production "$@"
}
if ! work_bootstrap --dry-run >/tmp/work-bootstrap.out 2>&1; then
  if grep -qi 'already' /tmp/work-bootstrap.out; then echo "Work space already in place."; else cat /tmp/work-bootstrap.out >&2; exit 1; fi
else
  work_bootstrap
fi

step "Control: deployments, Demo plans and one credential per product"
"$here/bin/make-env.sh" >/dev/null
demo up -d control-api
wait_healthy control-api
out="$(demo run --rm -T -e SEED_STEP=catalogue control-seed node /seed/control-demo.cjs)"
for name in WORK_CONTROL_TOKEN SCHOOL_CONTROL_TOKEN DOCS_CONTROL_TOKEN; do
  value="$(printf '%s\n' "$out" | sed -n "s/^$name=//p" | tail -1)"
  if [ -n "$value" ]; then remember "$name" "$value"; fi
  [ -n "$(recall "$name")" ] || { echo "first-setup: Control issued no $name and none is remembered (REISSUE=yes)" >&2; exit 1; }
done
"$here/bin/make-env.sh" >/dev/null

step "School: the demo school, its administrator invited by Munaxa sign-in"
demo up -d
demo run --rm -T -e APPLY=yes -e INVITE_ADMIN=yes \
  -e SCHOOL_SLUG="$SCHOOL_SLUG" -e SCHOOL_NAME="$SCHOOL_NAME" -e ADMIN_EMAIL="$OWNER_EMAIL" \
  school-api node dist/ops/provision-school.js

step "Docs: the company's Docs space"
if [ -z "$(recall DOCS_TENANT_ID)" ]; then
  set +e
  out="$(ADMIN_PASSWORD="$(openssl rand -base64 30)" demo run --rm -T \
    -e ADMIN_EMAIL="$OWNER_EMAIL" -e ADMIN_NAME="$OWNER_NAME" -e ADMIN_PASSWORD docs-provision)"
  code=$?
  set -e
  [ "$code" -eq 0 ] || { echo "first-setup: Docs provisioning failed ($code)" >&2; exit 1; }
  remember DOCS_TENANT_ID "$(printf '%s\n' "$out" | awk '$1 == "tenant" { print $2; exit }')"
  "$here/bin/make-env.sh" >/dev/null
  demo up -d docs-api docs-web
fi

step "Control: the customer \"Munaxa Demo\" holding each product's space"
for service in work-api school-api docs-api; do wait_healthy "$service" || true; done
demo run --rm -T -e SEED_STEP=company control-seed node /seed/control-demo.cjs

step "Work: the demo company (people, calendar, attendance, leave, payroll)"
loader="$DEMO_HOME/tools/work-testing-data"
if [ ! -s "$loader/load-synthetic.mjs" ]; then
  rm -rf "$loader.new" && mkdir -p "$loader.new"
  curl -fsSL https://codeload.github.com/munaxa/munaxa-work/tar.gz/main |
    tar -xz -C "$loader.new" --strip-components=3 --wildcards '*/tooling/testing-data/*'
  mv "$loader.new" "$loader"
fi
install -d -m 700 -o 1000 -g 1000 "$secrets/loader"
install -m 600 -o 1000 -g 1000 /dev/null "$secrets/loader/password"
generated LOADER_PASSWORD >"$secrets/loader/password"
demo run --rm -T work-loader node load-synthetic.mjs --dataset demo --dry-run-first --mfa-enroll \
  --admit-member "$(recall OWNER_SUB)"
rm -f "$secrets/loader/password"

step "Done"
demo ps --format 'table {{.Service}}\t{{.Status}}'
echo "The owner signs in as $OWNER_EMAIL; the password is OWNER_PASSWORD in $secrets/generated.env."
