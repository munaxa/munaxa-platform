#!/usr/bin/env bash
# Munaxa's own map: bootstrap apply in two steps (infra/aws/bootstrap/maps.tf).
# Run as root in AWS CloudShell, eu-central-1:
#   bash maps-owner-cloudshell.sh <main commit> 1   # bucket, CloudFront, certificate, publisher, budget
#   bash maps-owner-cloudshell.sh <main commit> 2   # after the certificate is ISSUED: serve maps.munaxa.com
# Prints no state contents, secrets or credentials. Every check is a hard stop. The apply runs only
# when every check passed and you type APPLY.
set -uo pipefail
PIN="${1:-}"; STEP="${2:-}"
[[ "$PIN" =~ ^[0-9a-f]{40}$ ]] && [[ "$STEP" =~ ^[12]$ ]] || { echo "usage: bash $0 <40-character main commit> 1|2"; exit 1; }
W=/tmp/munaxa-maps-$STEP; rm -rf "$W"; mkdir -p "$W"; cd "$W" || exit 1
exec > >(tee -a "$W/maps.log") 2>&1
stop() { echo; echo "STOP: $*"; echo "Nothing was applied after this point. Paste $W/maps.log to the thread."; exit 1; }
ok()   { echo "OK   $*"; }
B=munaxa-shared-tfstate-229251310592
export AWS_REGION=eu-central-1 AWS_DEFAULT_REGION=eu-central-1
date -u +"start %FT%TZ step $STEP"

echo "== 1 identity"
ARN=$(aws sts get-caller-identity --query Arn --output text) || stop "get-caller-identity failed"
[ "$ARN" = "arn:aws:iam::229251310592:root" ] || stop "caller is $ARN, expected root of 229251310592"; ok "$ARN"

echo "== 2 Terraform 1.16.5"
curl -fsSLO https://releases.hashicorp.com/terraform/1.16.5/terraform_1.16.5_linux_amd64.zip || stop "download"
echo "2bc2fcfff033265c9e02ca0351f01794eb122f62a9b2a49a3294b9e49eaab5e4  terraform_1.16.5_linux_amd64.zip" | sha256sum -c - || stop "terraform checksum"
unzip -o -q terraform_1.16.5_linux_amd64.zip terraform && export PATH=$W:$PATH TF_IN_AUTOMATION=1
terraform version | head -1

echo "== 3 pinned clone"
git clone -q https://github.com/munaxa/munaxa-platform.git && cd munaxa-platform || stop "clone"
git checkout -q --detach "$PIN" && [ "$(git rev-parse HEAD)" = "$PIN" ] || stop "HEAD is not $PIN"
git merge-base --is-ancestor "$PIN" origin/main || stop "$PIN is not on main"
[ -f infra/aws/bootstrap/maps.tf ] || stop "maps.tf missing at $PIN"
ok "pin $PIN"
cd infra/aws/bootstrap

echo "== 4 init, tests"
terraform init -reconfigure -input=false -no-color > "$W/init.txt" 2>&1 || { tail -20 "$W/init.txt"; stop "init"; }
grep -iE 'Do you want to (copy|migrate)|migrate-state' "$W/init.txt" && stop "init mentions a state migration"
terraform test -no-color > "$W/test.txt" 2>&1; T=$?; tail -1 "$W/test.txt"; [ $T = 0 ] || stop "terraform test exit $T"

echo "== 5 saved plan and checks"
VARS=(-var maps_enabled=true)
[ "$STEP" = 2 ] && VARS+=(-var maps_host_enabled=true)
if [ "$STEP" = 2 ]; then
  S=$(aws acm list-certificates --region us-east-1 --query "CertificateSummaryList[?DomainName=='maps.munaxa.com'].Status" --output text)
  [ "$S" = ISSUED ] || stop "certificate for maps.munaxa.com is '$S', not ISSUED: add the validation record in Cloudflare and wait"
  ok "certificate ISSUED"
fi
terraform plan -input=false -lock-timeout=60s -no-color "${VARS[@]}" -out="$W/maps.tfplan" > "$W/plan.txt" 2>&1; P=$?
grep -E '^Plan:|No changes|changed outside of Terraform|Error' "$W/plan.txt"
[ $P = 0 ] || stop "plan exit $P"
terraform show -json "$W/maps.tfplan" > "$W/plan.json"
# Drift is allowed only on the map's own resources: AWS updates their status after step 1 (the
# certificate is issued, the distribution is deployed). What the plan changes is checked below.
jq -r '(.resource_drift // [])[]|.address' "$W/plan.json" | LC_ALL=C sort -u > "$W/drift.txt"
if [ -s "$W/drift.txt" ]; then
  cat "$W/drift.txt"
  grep -vE '^aws_[a-z0-9_]+\.maps(_publisher)?\[0\]$' "$W/drift.txt" && stop "drift outside the map"
  ok "only map resources changed outside Terraform (status after step 1)"
fi
jq -r '.resource_changes[]|select(.change.actions!=["no-op"])|"\(.address) \(.change.actions|join("+"))"' "$W/plan.json" | LC_ALL=C sort > "$W/actual.txt"
if [ "$STEP" = 1 ]; then
  printf '%s create\n' aws_acm_certificate.maps[0] aws_budgets_budget.maps[0] aws_cloudfront_distribution.maps[0] \
    aws_cloudfront_origin_access_control.maps[0] aws_cloudfront_response_headers_policy.maps[0] \
    aws_iam_role.maps_publisher[0] aws_iam_role_policy.maps_publisher[0] aws_s3_bucket.maps[0] \
    aws_s3_bucket_cors_configuration.maps[0] aws_s3_bucket_lifecycle_configuration.maps[0] \
    aws_s3_bucket_ownership_controls.maps[0] aws_s3_bucket_policy.maps[0] \
    aws_s3_bucket_public_access_block.maps[0] aws_s3_bucket_server_side_encryption_configuration.maps[0] \
    | LC_ALL=C sort > "$W/expected.txt"
else
  echo 'aws_cloudfront_distribution.maps[0] update' > "$W/expected.txt"
fi
diff "$W/expected.txt" "$W/actual.txt" || stop "the plan changes something other than the map"
ok "$(wc -l < "$W/actual.txt") changes, all of them the map"

echo "== 6 apply"
read -r -p "Type APPLY to apply this saved plan: " A
[ "$A" = APPLY ] || stop "not applied (you typed '$A')"
terraform apply -input=false -no-color "$W/maps.tfplan" > "$W/apply.txt" 2>&1; AE=$?
tail -3 "$W/apply.txt"; [ $AE = 0 ] || stop "apply failed"
terraform plan -input=false -detailed-exitcode -no-color "${VARS[@]}" > "$W/post.txt" 2>&1; PE=$?
tail -1 "$W/post.txt"; [ $PE = 0 ] || stop "post-apply plan not clean (exit $PE)"
ok "applied, post-apply plan clean"

echo "== 7 what comes next"
terraform output -json maps | jq '{bucket, publisher_role_arn, distribution_domain, host, host_enabled, certificate_status, certificate_dns_records}'
if [ "$STEP" = 1 ]; then
  echo "In Cloudflare (munaxa.com, DNS only, grey cloud) add:"
  echo "  1. the certificate_dns_records CNAME above"
  echo "  2. CNAME maps -> the distribution_domain above"
  echo "Then tell the thread. Step 2 runs once the certificate is ISSUED."
fi
date -u +"done %FT%TZ step $STEP"
