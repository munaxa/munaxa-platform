#!/usr/bin/env bash
# Generates every secret and every service's settings for the demo server, on the server itself.
#
#   sudo deploy/oracle-demo/bin/make-env.sh
#
# Writes $DEMO_HOME/secrets/*.env and key files (root only, 0600 in a 0700 folder). Secrets are made
# here with openssl and never leave the server: nothing is printed, nothing is sent anywhere. Run it
# once; a second run keeps every existing secret (so the databases' passwords stay valid) and only
# fills in what is missing, then rewrites the service files from them.
#
# Values only known after the first setup (the organisation's id, the owner's account id, each
# product's Control credential) are filled in by bin/first-setup.sh, into state.env.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config/demo.conf
. "$here/config/demo.conf"
DEMO_HOME="${DEMO_HOME_OVERRIDE:-$DEMO_HOME}"

umask 077
secrets="$DEMO_HOME/secrets"
mkdir -p "$secrets"
chmod 700 "$secrets"
store="$secrets/generated.env"
touch "$store" "$secrets/state.env"

# keep NAME VALUE: store VALUE under NAME unless NAME is already stored.
keep() {
  grep -q "^$1=" "$store" || printf '%s=%s\n' "$1" "$2" >>"$store"
}
rnd() { openssl rand -hex 32; }                  # 64 hex characters: alphanumeric, URL-safe
b64key() { openssl rand 32 | basenc --base64url | tr -d '='; } # 32 bytes, base64url

keep PG_SUPERUSER_PASSWORD "$(rnd)"
for p in IDENTITY CONTROL WORK SCHOOL; do
  keep "${p}_OWNER_PASSWORD" "$(rnd)"
  keep "${p}_APP_PASSWORD" "$(rnd)"
done
keep EDMS_OWNER_PASSWORD "$(rnd)"
keep EDMS_APP_PASSWORD "$(rnd)"
keep EDMS_BACKUP_PASSWORD "$(rnd)"
keep IDENTITY_REDIS_PASSWORD "$(rnd)"
keep DOCS_REDIS_PASSWORD "$(rnd)"
keep IDENTITY_SIGNING_SECRET "$(rnd)"
keep MFA_KEY "$(b64key)"
keep IDENTITY_PRODUCT_CREDENTIAL_WORK "$(rnd)"
keep SCHOOL_CLIENT_SECRET "$(b64key)"
keep DOCS_CLIENT_SECRET "$(b64key)"
keep WORK_CLOUD_CLIENT_SECRET "$(b64key)"
keep DOCS_CLOUD_CLIENT_SECRET "$(b64key)"
keep WORK_PII_MATCH_SECRET "$(rnd)"
keep SCHOOL_JWT_ACCESS_SECRET "$(rnd)"
keep SCHOOL_JWT_REFRESH_SECRET "$(rnd)"
keep DOCS_JWT_ACCESS_SECRET "$(rnd)"
keep DOCS_SIGNATURE_WITNESS_SECRET "$(rnd)"
keep DOCS_AUDIT_CHECKPOINT_SECRET "$(rnd)"
keep DOCS_MFA_TOTP_SEALING_KEY "$(rnd)"
keep DOCS_METRICS_SCRAPE_TOKEN "$(rnd)"
keep FILES_RPC_SECRET "$(openssl rand -hex 32)"
for p in WORK SCHOOL DOCS; do
  # Garage's own key format: "GK" and 24 hex digits, and a 64-digit secret.
  keep "${p}_S3_ACCESS_KEY" "GK$(openssl rand -hex 12)"
  keep "${p}_S3_SECRET_KEY" "$(openssl rand -hex 32)"
done
# The mail capture stands in for Resend (bin/../mail-relay): products send to "api.resend.com",
# which the demo's own network resolves to the front door. The key only has Resend's shape.
keep MAIL_CAPTURE_KEY "re_demo_$(openssl rand -hex 16)"
keep MAIL_UI_PASSWORD "$(openssl rand -hex 12)"
keep OPERATOR_GATE_PASSWORD "$(openssl rand -hex 12)"
keep OWNER_PASSWORD "Demo-$(openssl rand -hex 6)-$(openssl rand -hex 6)"
# The Work demo loader's own account (bin/first-setup.sh), never a person's.
keep LOADER_PASSWORD "Loader-$(openssl rand -hex 8)-$(openssl rand -hex 8)"

# Key pairs: Identity's token signing key and Control's licence signing key (ES256, P-256), and the
# database's TLS certificate (the products' database bootstrap insists on sslmode=require).
for pair in identity-signing control-licence; do
  if [ ! -s "$secrets/$pair.pem" ]; then
    openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$secrets/$pair.pem" 2>/dev/null
  fi
  openssl pkey -in "$secrets/$pair.pem" -pubout -out "$secrets/$pair.pub.pem" 2>/dev/null
done
if [ ! -s "$secrets/postgres-tls.key" ]; then
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 3650 \
    -subj "/CN=postgres" -keyout "$secrets/postgres-tls.key" -out "$secrets/postgres-tls.crt" 2>/dev/null
fi
# The postgres image runs as uid 70 and needs to read its key.
chown 70:70 "$secrets/postgres-tls.key" "$secrets/postgres-tls.crt" 2>/dev/null || true

set -a
# shellcheck disable=SC1090
. "$store"
# shellcheck disable=SC1090
. "$secrets/state.env"
set +a

ID_KID=identity-demo-2026-12
LICENCE_KID=control-licence-demo-2026-12
public_keys=$(jq -cn --arg kid "$ID_KID" --rawfile pem "$secrets/identity-signing.pub.pem" '[{kid:$kid,publicKey:$pem}]')
licence_pub=$(cat "$secrets/control-licence.pub.pem")
pg() { printf 'postgresql://%s:%s@postgres:5432/%s' "$1" "$2" "$3"; }

# write FILE: the service settings, one KEY=VALUE per line (docker compose env_file format: values
# are taken literally, so JSON and PEM go in as one line with \n escapes where needed).
write() { cat >"$secrets/$1"; }
oneline() { awk 'BEGIN{ORS="\\n"} {print}' | sed 's/\\n$//'; }

write postgres.env <<EOF
POSTGRES_USER=postgres
POSTGRES_PASSWORD=$PG_SUPERUSER_PASSWORD
POSTGRES_DB=postgres
POSTGRES_INITDB_ARGS=--encoding=UTF8 --locale=C
TZ=UTC
EOF

write db-admin.env <<EOF
PGHOST=postgres
PGPORT=5432
PGUSER=postgres
PGPASSWORD=$PG_SUPERUSER_PASSWORD
IDENTITY_APP_URL=$(pg identity_app "$IDENTITY_APP_PASSWORD" identity)
IDENTITY_OWNER_URL=$(pg identity_owner "$IDENTITY_OWNER_PASSWORD" identity)
CONTROL_APP_URL=$(pg control_app "$CONTROL_APP_PASSWORD" control)
CONTROL_OWNER_URL=$(pg control_owner "$CONTROL_OWNER_PASSWORD" control)
WORK_APP_URL=$(pg work_app "$WORK_APP_PASSWORD" work)
WORK_OWNER_URL=$(pg work_owner "$WORK_OWNER_PASSWORD" work)
SCHOOL_APP_URL=$(pg munaxa_app "$SCHOOL_APP_PASSWORD" school)
SCHOOL_OWNER_URL=$(pg school_owner "$SCHOOL_OWNER_PASSWORD" school)
EDMS_APP_PASSWORD=$EDMS_APP_PASSWORD
EDMS_BACKUP_PASSWORD=$EDMS_BACKUP_PASSWORD
DATABASE_MIGRATION_URL=$(pg edms_owner "$EDMS_OWNER_PASSWORD" "$DOCS_TENANT_DATABASE")
TENANT_DATABASE=$DOCS_TENANT_DATABASE
DOCS_DIRECTORY_DATABASE=$DOCS_DIRECTORY_DATABASE
EOF

write files.env <<EOF
GARAGE_RPC_SECRET=$FILES_RPC_SECRET
WORK_S3_ACCESS_KEY=$WORK_S3_ACCESS_KEY
WORK_S3_SECRET_KEY=$WORK_S3_SECRET_KEY
SCHOOL_S3_ACCESS_KEY=$SCHOOL_S3_ACCESS_KEY
SCHOOL_S3_SECRET_KEY=$SCHOOL_S3_SECRET_KEY
DOCS_S3_ACCESS_KEY=$DOCS_S3_ACCESS_KEY
DOCS_S3_SECRET_KEY=$DOCS_S3_SECRET_KEY
WORK_FILES_BUCKET=$WORK_FILES_BUCKET
SCHOOL_FILES_BUCKET=$SCHOOL_FILES_BUCKET
DOCS_FILES_BUCKET=$DOCS_FILES_BUCKET
EOF

write identity-cache.env <<EOF
REDIS_PASSWORD=$IDENTITY_REDIS_PASSWORD
EOF
write docs-cache.env <<EOF
REDIS_PASSWORD=$DOCS_REDIS_PASSWORD
EOF

write mail.env <<EOF
MAIL_CAPTURE_KEY=$MAIL_CAPTURE_KEY
EOF
# Mailpit's page of captured mail: user "demo" and MAIL_UI_PASSWORD (htpasswd, bcrypt).
# The Control portal's extra password (user "operator"), checked by the front door (bcrypt).
hash() { docker run --rm caddy:2-alpine caddy hash-password --plaintext "$1"; }
if [ ! -s "$secrets/mail-ui-auth" ] || [ ! -s "$secrets/front-door.env" ]; then
  printf 'demo:%s\n' "$(hash "$MAIL_UI_PASSWORD")" >"$secrets/mail-ui-auth"
  # Single quotes: compose would otherwise read the $ signs of the bcrypt hash as variables.
  printf "OPERATOR_GATE_HASH='%s'\n" "$(hash "$OPERATOR_GATE_PASSWORD")" >"$secrets/front-door.env"
fi
# Mailpit runs as uid 1000 and reads its password file.
chown 1000:1000 "$secrets/mail-ui-auth" 2>/dev/null || true
# The Cloudflare tunnel's token, written by bin/set-tunnel-token.sh; empty until then.
[ -e "$secrets/tunnel.env" ] || : >"$secrets/tunnel.env"

# Every product trusts the front door's own certificate authority (Caddy's internal CA), which signs
# the demo names and the stand-in for api.resend.com on the demo network.
NODE_CA=NODE_EXTRA_CA_CERTS=/demo-ca/root.crt

write identity.env <<EOF
NODE_ENV=production
PORT=4001
$NODE_CA
DATABASE_URL=$(pg identity_app "$IDENTITY_APP_PASSWORD" identity)
REDIS_URL=redis://:$IDENTITY_REDIS_PASSWORD@identity-cache:6379
IDENTITY_BASE_URL=https://$ID_HOST
IDENTITY_AUTH_AUDIENCE=munaxa-work,munaxa-control
IDENTITY_SIGNING_ALGORITHM=ES256
IDENTITY_SIGNING_KID=$ID_KID
IDENTITY_SIGNING_PRIVATE_KEY_FILE=/run/demo-secrets/identity-signing.pem
IDENTITY_SIGNING_SECRET=$IDENTITY_SIGNING_SECRET
IDENTITY_DEFAULT_ORGANISATION=$ORGANISATION_SLUG
CSRF_TRUSTED_ORIGINS=https://$ID_HOST,https://$WORK_HOST,https://$OPERATOR_HOST
LOG_PRETTY=false
TRUST_PROXY_HOPS=2
SESSION_IDLE_TIMEOUT=1h
MFA_ENCRYPTION_KEYS=mfa-demo-2026-12=$MFA_KEY
MFA_ENCRYPTION_PRIMARY_KID=mfa-demo-2026-12
MFA_POLICY=privileged
MFA_PRIVILEGED_ROLES=control-operator-admin,control-operator-viewer
IDENTITY_PASSWORD_RESET=enabled
IDENTITY_PASSWORD_RESET_URL=https://$ID_HOST/api/auth/password/reset
IDENTITY_EMAIL_TRANSPORT=resend
IDENTITY_EMAIL_FROM=no-reply@mail.munaxa.com
IDENTITY_EMAIL_FROM_NAME=Munaxa Demo
IDENTITY_EMAIL_RESEND_API_KEY=$MAIL_CAPTURE_KEY
IDENTITY_ORGANISATION_API=enabled
IDENTITY_PRODUCT_CREDENTIAL_WORK=$IDENTITY_PRODUCT_CREDENTIAL_WORK
IDENTITY_TOKEN_PRODUCT_GRANTS=omit
IDENTITY_OIDC_PROVIDER=enabled
IDENTITY_OIDC_CLIENTS=$SCHOOL_CLIENT_ID|$ORGANISATION_SLUG|https://$SCHOOL_HOST/api/v1/auth/identity/callback;$DOCS_CLIENT_ID|$ORGANISATION_SLUG|https://$DOCS_HOST/auth/federation/callback;$WORK_CLOUD_CLIENT_ID|*|https://$WORK_HOST/oidc/not-used;$DOCS_CLOUD_CLIENT_ID|*|https://$DOCS_HOST/auth/federation/callback
IDENTITY_OIDC_CLIENT_SECRETS=$SCHOOL_CLIENT_ID=$SCHOOL_CLIENT_SECRET,$DOCS_CLIENT_ID=$DOCS_CLIENT_SECRET,$WORK_CLOUD_CLIENT_ID=$WORK_CLOUD_CLIENT_SECRET,$DOCS_CLOUD_CLIENT_ID=$DOCS_CLOUD_CLIENT_SECRET
IDENTITY_OIDC_ACCOUNT_INVITES=enabled
IDENTITY_OIDC_INVITE_CLIENTS=$SCHOOL_CLIENT_ID,$WORK_CLOUD_CLIENT_ID,$DOCS_CLOUD_CLIENT_ID
IDENTITY_OIDC_ORGANISATION_CLIENTS=$WORK_CLOUD_CLIENT_ID,$DOCS_CLOUD_CLIENT_ID
IDENTITY_NATIVE_SIGN_IN=enabled
IDENTITY_NATIVE_CLIENTS=work-mobile|https://$WORK_HOST/app/signed-in;school-mobile|https://$SCHOOL_HOST/app/signed-in|$SCHOOL_CLIENT_ID
IDENTITY_PASSKEYS=enabled
IDENTITY_PASSKEY_WEB_ORIGINS=https://$WORK_HOST,https://$OPERATOR_HOST
EOF

write identity-migrate.env <<EOF
NODE_ENV=production
DATABASE_MIGRATION_URL=$(pg identity_owner "$IDENTITY_OWNER_PASSWORD" identity)
EOF

write identity-bootstrap.env <<EOF
NODE_ENV=production
DIRECT_DATABASE_URL=$(pg identity_owner "$IDENTITY_OWNER_PASSWORD" identity)
IDENTITY_OWNER_EMAIL=${OWNER_EMAIL:-admin.tamer@munaxa.com}
IDENTITY_OWNER_PASSWORD=$OWNER_PASSWORD
EOF

write control-api.env <<EOF
NODE_ENV=production
PORT=3100
$NODE_CA
DATABASE_URL=$(pg control_app "$CONTROL_APP_PASSWORD" control)
OPERATOR_AUTH_ISSUER=https://$ID_HOST
OPERATOR_AUTH_AUDIENCE=munaxa-control
OPERATOR_AUTH_PUBLIC_KEYS=$public_keys
OPERATOR_ORGANISATION_ID=${ORGANISATION_ID:-00000000-0000-4000-8000-000000000000}
OPERATOR_REQUIRE_MFA=true
OPERATOR_SUBJECT_ALLOWLIST=${OWNER_SUB:-00000000-0000-4000-8000-000000000000}
LICENCE_SIGNING_BACKEND=FILE
LICENCE_SIGNING_PRIVATE_KEY_FILE=/run/demo-secrets/control-licence.pem
LICENCE_SIGNING_KID=$LICENCE_KID
LICENCE_SIGNING_ALGORITHM=ES256
TRUST_PROXY_HOPS=2
EOF

write control-migrate.env <<EOF
NODE_ENV=production
DATABASE_MIGRATION_URL=$(pg control_owner "$CONTROL_OWNER_PASSWORD" control)
EOF

write control-portal.env <<EOF
NODE_ENV=production
PORT=3200
HOSTNAME=0.0.0.0
CONTROL_API_URL=http://control-api:3100
EOF

write work-api.env <<EOF
NODE_ENV=production
$NODE_CA
DATABASE_URL=$(pg work_app "$WORK_APP_PASSWORD" work)
PII_MATCH_SECRET=$WORK_PII_MATCH_SECRET
PLATFORM_AUTH_ISSUER=https://$ID_HOST
PLATFORM_AUTH_AUDIENCE=munaxa-work
PLATFORM_AUTH_ALGORITHM=ES256
PLATFORM_AUTH_PUBLIC_KEYS=$public_keys
IDENTITY_PRODUCT_CREDENTIAL=$IDENTITY_PRODUCT_CREDENTIAL_WORK
LICENSING_MODE=CONTROL_PLANE
CONTROL_PLANE_URL=https://$CONTROL_API_HOST
CONTROL_PLANE_TOKEN=${WORK_CONTROL_TOKEN:-not-issued-yet-0000000000000000000000000}
OPENAPI_ENABLED=false
DOCUMENTS_STORAGE=s3
DOCUMENTS_S3_BUCKET=$WORK_FILES_BUCKET
DOCUMENTS_S3_REGION=us-east-1
AWS_ENDPOINT_URL_S3=$S3_ENDPOINT
AWS_ACCESS_KEY_ID=$WORK_S3_ACCESS_KEY
AWS_SECRET_ACCESS_KEY=$WORK_S3_SECRET_KEY
TRUST_PROXY_HOPS=2
WORK_CLOUD_SETUP=enabled
WORK_CLOUD_SETUP_CLIENT_ID=$WORK_CLOUD_CLIENT_ID
WORK_CLOUD_SETUP_CLIENT_SECRET=$WORK_CLOUD_CLIENT_SECRET
EOF

write work-migrate.env <<EOF
NODE_ENV=production
PLATFORM_AUTH_ISSUER=https://$ID_HOST
DATABASE_MIGRATION_URL=$(pg work_owner "$WORK_OWNER_PASSWORD" work)
EOF

for portal in admin:3001 employee-portal:3002 manager-portal:3003; do
  name="${portal%%:*}" port="${portal##*:}"
  write "work-$name.env" <<EOF
NODE_ENV=production
PORT=$port
WORK_API_URL=http://work-api:3000
PLATFORM_SIGN_IN_URL=https://$WORK_HOST/api/auth/login
WORK_PUBLIC_ORIGIN=https://$WORK_HOST
EOF
done

write school-api.env <<EOF
NODE_ENV=production
PORT=4000
$NODE_CA
DATABASE_URL=$(pg munaxa_app "$SCHOOL_APP_PASSWORD" school)
API_GLOBAL_PREFIX=api
API_VERSION=v1
CORS_ORIGINS=https://$SCHOOL_HOST
JWT_ACCESS_SECRET=$SCHOOL_JWT_ACCESS_SECRET
JWT_REFRESH_SECRET=$SCHOOL_JWT_REFRESH_SECRET
JWT_ACCESS_TTL=900
JWT_REFRESH_TTL=2592000
EMAIL_SENDER_DOMAIN=mail.munaxa.com
RESEND_API_KEY=$MAIL_CAPTURE_KEY
LICENSING_MODE=CONTROL_PLANE
CONTROL_PLANE_URL=https://$CONTROL_API_HOST
CONTROL_PLANE_TOKEN=${SCHOOL_CONTROL_TOKEN:-not-issued-yet-0000000000000000000000000}
AWS_S3_BUCKET=$SCHOOL_FILES_BUCKET
AWS_REGION=us-east-1
AWS_S3_ENDPOINT=$S3_ENDPOINT
AWS_ACCESS_KEY_ID=$SCHOOL_S3_ACCESS_KEY
AWS_SECRET_ACCESS_KEY=$SCHOOL_S3_SECRET_KEY
STAFF_PASSWORD_SIGN_IN=disabled
IDENTITY_SIGN_IN=enabled
IDENTITY_ISSUER=https://$ID_HOST
IDENTITY_PUBLIC_KEYS=$public_keys
IDENTITY_SIGN_IN_REDIRECT_URI=https://$SCHOOL_HOST/api/v1/auth/identity/callback
IDENTITY_SIGN_IN_CLIENTS=$SCHOOL_SLUG|$SCHOOL_CLIENT_ID|$ORGANISATION_SLUG
IDENTITY_SIGN_IN_CLIENT_SECRETS=$SCHOOL_CLIENT_ID=$SCHOOL_CLIENT_SECRET
IDENTITY_APP_REDIRECT_URI=com.munaxa.teacher://signed-in,com.munaxa.driver://signed-in
IDENTITY_APP_TEST_SCHEMES=allowed
EOF

write school-migrate.env <<EOF
NODE_ENV=production
DATABASE_MIGRATION_URL=$(pg school_owner "$SCHOOL_OWNER_PASSWORD" school)
EOF

write school-admin.env <<EOF
NODE_ENV=production
PORT=3000
HOSTNAME=0.0.0.0
EOF

docs_db() { printf 'postgresql://%s:%s@postgres:5432/%s' "$1" "$2" "$3"; }
catalogue=$(jq -cn \
  --arg app "postgresql://edms_app:$EDMS_APP_PASSWORD@postgres:5432/edms_{slug}" \
  --arg owner "postgresql://edms_owner:$EDMS_OWNER_PASSWORD@postgres:5432/edms_{slug}" \
  --arg bucket "$DOCS_FILES_BUCKET" --arg id "${DOCS_TENANT_ID:-}" \
  --arg slug "$DOCS_TENANT_SLUG" --arg name "$DOCS_TENANT_NAME" '
  {defaults:{databaseUrlTemplate:$app, migrationUrlTemplate:$owner,
    storage:{driver:"S3", container:$bucket, region:"us-east-1", prefixTemplate:"{slug}"},
    search:{indexTemplate:"{slug}"}},
   tenants:(if $id == "" then [] else [{id:$id, slug:$slug, name:$name}] end)}')

docs_common() {
  cat <<EOF
NODE_ENV=production
PORT=3001
$NODE_CA
NODE_OPTIONS=--max-old-space-size=1024
LOG_LEVEL=info
DATABASE_POOL_SIZE=5
CORS_ORIGINS=https://$DOCS_HOST
WEB_BASE_URL=https://$DOCS_HOST
TRUST_PROXY=$DEMO_SUBNET
REDIS_URL=redis://:$DOCS_REDIS_PASSWORD@docs-cache:6379
JWT_ACCESS_SECRET=$DOCS_JWT_ACCESS_SECRET
SIGNATURE_WITNESS_SECRET=$DOCS_SIGNATURE_WITNESS_SECRET
AUDIT_CHECKPOINT_SECRET=$DOCS_AUDIT_CHECKPOINT_SECRET
MFA_TOTP_SEALING_KEY=$DOCS_MFA_TOTP_SEALING_KEY
METRICS_DRIVER=PROMETHEUS
METRICS_SCRAPE_TOKEN=$DOCS_METRICS_SCRAPE_TOKEN
STORAGE_DRIVER=S3
STORAGE_BUCKET=$DOCS_FILES_BUCKET
STORAGE_REGION=us-east-1
STORAGE_ENDPOINT=$S3_ENDPOINT
STORAGE_CREDENTIALS_SOURCE=STATIC
STORAGE_ACCESS_KEY_ID=$DOCS_S3_ACCESS_KEY
STORAGE_SECRET_ACCESS_KEY=$DOCS_S3_SECRET_KEY
STORAGE_PUBLIC_URL=https://$DOCS_HOST
MAIL_DRIVER=RESEND
MAIL_FROM_ADDRESS=docs@notify.munaxa.com
MAIL_RESEND_API_KEY=$MAIL_CAPTURE_KEY
AV_DRIVER=ICAP
AV_ICAP_URL=icap://docs-antivirus:1344/avscan
OPENAPI_ENABLED=false
LICENSING_MODE=CONTROL_PLANE
CONTROL_PLANE_URL=https://$CONTROL_API_HOST
CONTROL_PLANE_TOKEN=${DOCS_CONTROL_TOKEN:-not-issued-yet-0000000000000000000000000}
OUTBOUND_HTTP_ALLOWLIST=$CONTROL_API_HOST,$ID_HOST
PASSWORD_SIGN_IN=disabled
EOF
}

{
  docs_common
  cat <<EOF
DEPLOYMENT_PROFILE=CLOUD
QUEUE_CONSUMERS_ENABLED=true
DATABASE_URL=$(docs_db edms_app "$EDMS_APP_PASSWORD" "$DOCS_TENANT_DATABASE")
TENANT_CATALOGUE=$catalogue
TENANT_DIRECTORY_DATABASE=$DOCS_DIRECTORY_DATABASE
TENANT_CLOUD_DATABASE_TEMPLATE=edms_cloud_{slug}
MUNAXA_SIGN_IN_ISSUER=https://$ID_HOST
MUNAXA_SIGN_IN_TENANTS=$DOCS_TENANT_SLUG=$DOCS_CLIENT_ID
MUNAXA_SIGN_IN_CLIENT_SECRETS=$DOCS_CLIENT_ID=$DOCS_CLIENT_SECRET
MUNAXA_SIGN_IN_CLIENT_SECRETS_CLOUD=$DOCS_CLOUD_CLIENT_ID=$DOCS_CLOUD_CLIENT_SECRET
MUNAXA_SIGN_IN_CLOUD_CLIENT=$DOCS_CLOUD_CLIENT_ID
EOF
} | write docs-api.env

{
  docs_common
  cat <<EOF
DEPLOYMENT_PROFILE=ON_PREMISE
QUEUE_CONSUMERS_ENABLED=false
DATABASE_URL=$(docs_db edms_app "$EDMS_APP_PASSWORD" "$DOCS_TENANT_DATABASE")
TENANT_SLUG=$DOCS_TENANT_SLUG
TENANT_NAME=$DOCS_TENANT_NAME
EOF
} | write docs-provision.env

write docs-migrate.env <<EOF
NODE_ENV=production
TENANT_SLUG=$DOCS_TENANT_SLUG
DATABASE_MIGRATION_URL=$(docs_db edms_owner "$EDMS_OWNER_PASSWORD" "$DOCS_TENANT_DATABASE")
EOF

write docs-web.env <<EOF
NODE_ENV=production
PORT=3000
NEXT_PUBLIC_API_URL=http://docs-api:3001
PASSWORD_SIGN_IN=disabled
WEB_TRUST_PROXY=$DEMO_SUBNET
EOF

chmod 600 "$secrets"/*
echo "make-env: settings written to $secrets (nothing secret was printed)."
