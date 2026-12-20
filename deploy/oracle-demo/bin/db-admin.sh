#!/bin/sh
# Inside the db-admin job (compose.yml): the databases and roles, exactly as Testing makes them.
#
#   1. Identity, Control, Work and School: infra/aws/stack/scripts/db-bootstrap.sh, Testing's own
#      script (one database per product, an owner role for migrations and a runtime role).
#   2. Docs: the cluster roles, the tenant database and the directory database, from the same SQL
#      Testing's docs-db-admin task runs (infra/aws/stack/docs.tf and cloud-setup.tf).
#
# Idempotent. Passwords reach psql through \getenv only; nothing secret is printed.
set -eu

sh /demo/stack-scripts/db-bootstrap.sh

export PGDATABASE=postgres PGSSLMODE=require
{
  printf '%s\n' '\set ON_ERROR_STOP on'
  cat /demo/stack-scripts/docs-owner-password.sql
  cat /demo/stack-scripts/docs-cluster-roles.sql
  cat <<'SQL'
\getenv app_pw EDMS_APP_PASSWORD
\getenv backup_pw EDMS_BACKUP_PASSWORD
\getenv tenant_db TENANT_DATABASE
\getenv directory_db DOCS_DIRECTORY_DATABASE
ALTER ROLE edms_owner PASSWORD :'owner_pw';
ALTER ROLE edms_app PASSWORD :'app_pw';
SELECT 'CREATE ROLE edms_backup LOGIN BYPASSRLS' WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'edms_backup') \gexec
ALTER ROLE edms_backup PASSWORD :'backup_pw';
GRANT pg_read_all_data TO edms_backup;
GRANT edms_owner TO CURRENT_USER WITH SET TRUE;
SELECT format('CREATE DATABASE %I OWNER edms_owner', :'tenant_db') WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'tenant_db') \gexec
SELECT format('REVOKE CONNECT ON DATABASE %I FROM PUBLIC', :'tenant_db') \gexec
SELECT format('GRANT CONNECT ON DATABASE %I TO edms_owner, edms_app, edms_backup', :'tenant_db') \gexec
ALTER ROLE edms_owner CREATEDB;
SELECT format('CREATE DATABASE %I OWNER edms_owner', :'directory_db') WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'directory_db') \gexec
SELECT format('REVOKE CONNECT, TEMPORARY ON DATABASE %I FROM PUBLIC', :'directory_db') \gexec
SELECT format('GRANT CONNECT ON DATABASE %I TO edms_owner, edms_app, edms_backup', :'directory_db') \gexec
SQL
} | psql -X -q

echo "db-admin: Docs roles, $TENANT_DATABASE and $DOCS_DIRECTORY_DATABASE are in place."
