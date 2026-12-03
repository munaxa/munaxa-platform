#!/usr/bin/env bash
# Testing continuous deployment (report 2026-12-03-testing-continuous-deployment): plan the nonprod
# stack with the given image pins, refuse anything but image changes, apply, record the pins.
#
#   plan-and-apply.sh <pins.json> <up|down>
#
# Run from infra/aws/stack after `terraform init`, as the session deployer (AWS_* in the
# environment), with TF_VAR_deployer_role_arn and TF_VAR_deployer_session_name set, as aws-session.yml
# does. `up` keeps Testing's switches on (and its operator ranges, from OPERATOR_CIDRS, masked) and
# lets services move to their new task definitions; `down` keeps them off. The human-readable plan
# and the apply's output (attribute values, resource ids) stay out of the public log; the summary
# lists addresses and actions only, and scripts/aws/testing-cd/plan_guard.py decides.
set -euo pipefail

pins=$1 state=$2
root=$(git rev-parse --show-toplevel)
case "$state" in up) on=true; services=(--services) ;; down) on=false; services=() ;; *) echo "::error::state is up or down"; exit 2 ;; esac

python3 -I "$root/scripts/aws/testing-cd/pins.py" tfvars "$pins" images.tfvars.json

operator=()
if [ "$on" = true ] && [ -n "${OPERATOR_CIDRS:-}" ] && [ -n "${OPERATOR_CIDRS// /}" ]; then
  cidrs=$(jq -cn --arg s "$OPERATOR_CIDRS" '$s | split(",") | map(gsub("^\\s+|\\s+$"; "")) | map(select(length > 0)) | map(if test("^[0-9]{1,3}(\\.[0-9]{1,3}){3}$") then . + "/32" else . end)')
  for c in $(jq -r '.[]' <<<"$cidrs"); do echo "::add-mask::$c"; done
  operator=(-var "operator_cidrs=$cidrs")
fi

terraform plan -input=false -no-color -lock-timeout=10m -var-file=envs/nonprod.tfvars -var-file=images.tfvars.json \
  -var "edge_enabled=$on" -var "services_enabled=$on" "${operator[@]}" -out=tfplan > plan.stdout
grep -E '^Warning: ' plan.stdout | sort -u | sed 's/^/::warning::/' || true
rm -f plan.stdout
terraform show -json tfplan > plan.json
"$root/scripts/terraform/plan-summary.sh" plan.json | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
set +e
python3 -I "$root/scripts/aws/testing-cd/plan_guard.py" plan.json "${services[@]}" | tee guard.txt
code=${PIPESTATUS[0]}
set -e
rm -f plan.json
{ echo '```'; cat guard.txt; echo '```'; } >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
rm -f guard.txt
[ "$code" -eq 0 ] || { rm -f tfplan; exit 1; }

terraform apply -input=false -no-color -lock-timeout=10m tfplan > apply.stdout
grep -E '^Warning: ' apply.stdout | sort -u | sed 's/^/::warning::/' || true
rm -f apply.stdout tfplan images.tfvars.json
"$root/scripts/aws/testing-cd/put-pins.sh" . "$pins"
