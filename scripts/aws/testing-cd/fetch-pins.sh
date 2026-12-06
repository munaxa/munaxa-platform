#!/usr/bin/env bash
# Testing continuous deployment (report 2026-12-03-testing-continuous-deployment): fetch the image
# pins Testing runs, as a -var-file for every nonprod plan.
#
#   fetch-pins.sh <infra/aws/stack> <out.pins.json> <out.tfvars.json>
#
# Reads s3://<state bucket>/nonprod/testing-images.json with the caller's AWS credentials (any
# nonprod deployer may read nonprod/*). Not found (before the first deployment): the images map of
# envs/nonprod.tfvars. Any other error fails: a plan must never silently fall back to older pins.
# Prints where the pins came from, never a credential.
set -euo pipefail

stack=$1 pins_out=$2 tfvars_out=$3
here=$(cd "$(dirname "$0")" && pwd)
bucket=$(sed -nE 's/^bucket[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "$stack/envs/nonprod.backend.hcl")
[ -n "$bucket" ] || { echo "::error::cannot read the state bucket from envs/nonprod.backend.hcl"; exit 1; }
key=nonprod/testing-images.json

set +e
err=$(aws s3 cp "s3://$bucket/$key" "$pins_out" --only-show-errors 2>&1)
code=$?
set -e
if [ "$code" -eq 0 ]; then
  # An image the stack gained after the last deployment takes its first pin from the tfvars map.
  python3 -I "$here/pins.py" fill "$pins_out" "$stack/envs/nonprod.tfvars"
  echo "Testing image pins: s3://$bucket/$key"
elif grep -q '(404)' <<<"$err"; then
  python3 -I "$here/pins.py" seed "$stack/envs/nonprod.tfvars" "$pins_out"
  echo "Testing image pins: none deployed yet, the images map of envs/nonprod.tfvars"
else
  echo "::error::cannot read s3://$bucket/$key: $err"
  exit 1
fi
python3 -I "$here/pins.py" tfvars "$pins_out" "$tfvars_out"
