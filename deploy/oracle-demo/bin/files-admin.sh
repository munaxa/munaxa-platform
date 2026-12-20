#!/usr/bin/env bash
# File storage setup, run on the server against the running Garage container: the one-node layout,
# then one bucket per product and one key per product that reaches only its own bucket (as
# Testing's task roles do for S3). Idempotent. Prints no secret.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
garage() { "$here/bin/demo.sh" exec -T files /garage "$@"; }
secrets="${DEMO_HOME_OVERRIDE:?}/secrets"
# shellcheck disable=SC1091
. "$secrets/files.env"

for _ in $(seq 30); do garage status >/dev/null 2>&1 && break; sleep 2; done
if garage layout show 2>/dev/null | grep -q 'No nodes currently have a role'; then
  node="$(garage node id -q | cut -d@ -f1)"
  garage layout assign -z demo -c 100G "$node" >/dev/null
  garage layout apply --version 1 >/dev/null
fi

for product in WORK SCHOOL DOCS; do
  bucket_var="${product}_FILES_BUCKET" key_var="${product}_S3_ACCESS_KEY" secret_var="${product}_S3_SECRET_KEY"
  bucket="${!bucket_var}" key="${!key_var}"
  garage bucket info "$bucket" >/dev/null 2>&1 || garage bucket create "$bucket" >/dev/null
  if ! garage key info "$key" >/dev/null 2>&1; then
    # `key import` takes the secret as an argument: it is passed through docker exec into the
    # container only, never to a shell history or a log.
    garage key import --yes -n "${product,,}-demo" "$key" "${!secret_var}" >/dev/null
  fi
  garage bucket allow --read --write --key "$key" "$bucket" >/dev/null
  echo "files-admin: bucket $bucket and its own key are in place."
done
