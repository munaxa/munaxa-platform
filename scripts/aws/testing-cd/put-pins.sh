#!/usr/bin/env bash
# Testing continuous deployment: record the image pins Testing now runs, after a successful apply.
#
#   put-pins.sh <infra/aws/stack> <pins.json>
#
# Only testing-deploy.yml calls this, right after its apply. The object is encrypted with the state
# bucket's default key, like the state itself.
set -euo pipefail

stack=$1 pins=$2
here=$(cd "$(dirname "$0")" && pwd)
python3 -I "$here/pins.py" check "$pins"
bucket=$(sed -nE 's/^bucket[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "$stack/envs/nonprod.backend.hcl")
[ -n "$bucket" ] || { echo "::error::cannot read the state bucket from envs/nonprod.backend.hcl"; exit 1; }
python3 -I -c 'import json,sys; p=json.load(open(sys.argv[1])); json.dump({"images": p["images"]}, open(sys.argv[2], "w"), indent=2, sort_keys=True)' "$pins" "$pins.put"
aws s3 cp "$pins.put" "s3://$bucket/nonprod/testing-images.json" --content-type application/json --only-show-errors
rm -f "$pins.put"
echo "Recorded the Testing image pins: s3://$bucket/nonprod/testing-images.json"
