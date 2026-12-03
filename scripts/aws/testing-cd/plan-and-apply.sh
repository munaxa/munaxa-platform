#!/usr/bin/env bash
# Testing continuous deployment (report 2026-12-03-testing-continuous-deployment): plan the nonprod
# stack with the given image pins, refuse anything but image changes, then apply.
#
#   plan-and-apply.sh <pins.json> <up|down>
#
# Run from infra/aws/stack after `terraform init`, as the session deployer (AWS_* in the
# environment), with TF_VAR_deployer_role_arn and TF_VAR_deployer_session_name set, as aws-session.yml
# does. `up` keeps Testing's switches on (and its operator ranges, read from the state, masked) and
# lets services move to their new task definitions; `down` keeps them off. The human-readable plan
# and the apply's output (attribute values, resource ids) stay out of the public log; the summary
# lists addresses and actions only, and scripts/aws/testing-cd/plan_guard.py decides.
set -euo pipefail

pins=$1 state=$2
root=$(git rev-parse --show-toplevel)
case "$state" in up) on=true; services=(--services) ;; down) on=false; services=() ;; *) echo "::error::state is up or down"; exit 2 ;; esac

python3 -I "$root/scripts/aws/testing-cd/pins.py" tfvars "$pins" images.tfvars.json

operator=()
if [ "$on" = true ]; then
  # A running Testing keeps the operator ranges its session opened with: read from the live listener
  # rules in the state (never printed, masked), so this job needs no copy of the session's
  # OPERATOR_CIDRS secret. None: the operator host stays closed, as the session left it.
  cidrs=$(terraform show -json | jq -c '[.. | objects | select(.type? == "aws_lb_listener_rule") | .values.condition[]?.source_ip[]?.values[]?] | unique')
  for c in $(jq -r '.[]' <<<"$cidrs"); do echo "::add-mask::$c"; done
  if [ "$(jq length <<<"$cidrs")" -gt 0 ]; then operator=(-var "operator_cidrs=$cidrs"); fi
fi

terraform plan -input=false -no-color -lock-timeout=10m -var-file=envs/nonprod.tfvars -var-file=images.tfvars.json \
  -var "edge_enabled=$on" -var "services_enabled=$on" "${operator[@]}" -out=tfplan > plan.stdout
grep -E '^Warning: ' plan.stdout | sort -u | sed 's/^/::warning::/' || true
rm -f plan.stdout
terraform show -json tfplan > plan.json
"$root/scripts/terraform/plan-summary.sh" plan.json | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
set +e
python3 -I "$root/scripts/aws/testing-cd/plan_guard.py" plan.json --pins "$pins" "${services[@]}" | tee guard.txt
code=${PIPESTATUS[0]}
set -e
rm -f plan.json
{ echo '```'; cat guard.txt; echo '```'; } >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
rm -f guard.txt
[ "$code" -eq 0 ] || { rm -f tfplan; exit 1; }

terraform apply -input=false -no-color -lock-timeout=10m tfplan > apply.stdout
grep -E '^Warning: ' apply.stdout | sort -u | sed 's/^/::warning::/' || true
rm -f apply.stdout tfplan images.tfvars.json
# The caller records the pins (put-pins.sh) only once everything after the apply succeeded
# (review M-1: a failed migration must not be recorded as deployed).
