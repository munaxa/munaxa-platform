#!/usr/bin/env bash
# The evening `down` (aws-session.yml, schedule only): is a live Testing session still inside its own
# armed hard stop? GitHub starts the scheduled runs hours late (the '47 1 * * *' run started at
# 09:29 UTC on 29 Nov 2026 and took down a session that was in use). A session that was started
# through the workflow has its own cleanup armed: P at its hard stop H and S at H + 30 min, both
# running the session cleanup state machine. While those are still ahead, the session's own P and S
# take it down, so the scheduled run leaves it alone.
#
# Read-only: sts:GetCallerIdentity, scheduler:ListSchedules and scheduler:GetSchedule. It writes
# nothing. It prints `live=true` only when it proves, without any error, that a P and its S both
# exist exactly as the connector's `arm` creates them (ENABLED, at(...) in UTC, no flexible window,
# deleted after completion, the cleanup state machine through the backstop role, input
# {"dryRun": false}, 3 retries) and that P fires in the future and at most 6 hours from now (the
# longest `arm` allows). Anything else, including any AWS error or a malformed answer, prints
# `live=false`, so the scheduled run takes Testing down as before. It always exits 0: it must never
# block a shutdown. The AWS-side backstop at 21:00 UTC (infra/aws/stack/backstop.tf) is unchanged.
#
# With GITHUB_OUTPUT set, it also writes live=<true|false> there. Output: true/false, a reason code
# and schedule names only.
#
# Usage: scripts/aws/session-live-check.sh
set -uo pipefail

ACCOUNT=229251310592
REGION=eu-central-1
NAME=munaxa-nonprod-session-cleanup
SM_ARN="arn:aws:states:$REGION:$ACCOUNT:stateMachine:$NAME"
ROLE_ARN="arn:aws:iam::$ACCOUNT:role/munaxa-shared/munaxa-nonprod-session-backstop"
MAX_AHEAD=21600

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

answer() {
  echo "live=$1 reason=$2"
  if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "live=$1" >>"$GITHUB_OUTPUT"; fi
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    echo "### Live session check: live=$1 ($2)" >>"$GITHUB_STEP_SUMMARY"
  fi
  exit 0
}

call() {
  local out=$1
  shift
  aws --region "$REGION" --output json "$@" >"$out" 2>/dev/null || return 1
  jq -e 'type == "object"' "$out" >/dev/null 2>&1
}

now=$(date -u +%s)
[[ "$now" =~ ^[0-9]+$ ]] || answer false CLOCK

call "$work/who" sts get-caller-identity || answer false CALLER
[ "$(jq -r '.Account // ""' "$work/who")" = "$ACCOUNT" ] || answer false WRONG_ACCOUNT

call "$work/list" scheduler list-schedules --name-prefix "$NAME-p-" || answer false LIST
jq -e '.Schedules | type == "array"' "$work/list" >/dev/null 2>&1 || answer false LIST
mapfile -t ps < <(jq -r '.Schedules[].Name | strings | select(test("^munaxa-nonprod-session-cleanup-p-[0-9]{8}t[0-9]{4}$"))' "$work/list" | sort -u)
[ "${#ps[@]}" -gt 0 ] || answer false NO_SESSION_ARMED

# armed <name> <at expression>: the schedule exists exactly as `arm` creates it.
armed() {
  local name=$1 expression=$2 out="$work/s-$1"
  call "$out" scheduler get-schedule --name "$name" || return 1
  jq -e --arg e "$expression" --arg sm "$SM_ARN" --arg role "$ROLE_ARN" '
    .State == "ENABLED" and .ScheduleExpression == $e
    and ((.ScheduleExpressionTimezone // "UTC") == "UTC")
    and ((.FlexibleTimeWindow.Mode // "") == "OFF")
    and .ActionAfterCompletion == "DELETE"
    and (.Target.Arn // "") == $sm and (.Target.RoleArn // "") == $role
    and ((.Target.Input // "") | (try (fromjson == {"dryRun": false}) catch false))
    and (.Target.RetryPolicy.MaximumRetryAttempts // -1) == 3' "$out" >/dev/null 2>&1
}

for p in "${ps[@]}"; do
  stamp=${p##*-p-}
  h=$(date -u -d "${stamp:0:4}-${stamp:4:2}-${stamp:6:2}T${stamp:9:2}:${stamp:11:2}:00Z" +%s 2>/dev/null) || continue
  [ "$h" -gt "$now" ] && [ "$h" -le $((now + MAX_AHEAD)) ] || continue
  s=$((h + 1800))
  s_name="$NAME-s-$(date -u -d "@$s" +%Y%m%dt%H%M)"
  if armed "$p" "at($(date -u -d "@$h" +%Y-%m-%dT%H:%M:%S))" \
    && armed "$s_name" "at($(date -u -d "@$s" +%Y-%m-%dT%H:%M:%S))"; then
    echo "armed $p $s_name"
    answer true SESSION_ARMED
  fi
done
answer false NO_LIVE_SESSION_ARMED
