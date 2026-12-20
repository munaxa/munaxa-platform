#!/usr/bin/env bash
# `docker compose` for the demo, with the names from config/demo.conf.
#
#   bin/demo.sh up -d                  start (or update) everything that runs all the time
#   bin/demo.sh run --rm work-migrate  run a one-off job
#   bin/demo.sh ps | logs <service> | down
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
set -a
# shellcheck source=../config/demo.conf
. "$here/config/demo.conf"
DEMO_HOME="${DEMO_HOME_OVERRIDE:-$DEMO_HOME}"
WORK_FILES_HOST="$WORK_FILES_BUCKET.$DEMO_DOMAIN"
SCHOOL_FILES_HOST="$SCHOOL_FILES_BUCKET.$DEMO_DOMAIN"
DOCS_FILES_HOST="$DOCS_FILES_BUCKET.$DEMO_DOMAIN"
set +a
profiles=()
# `up` starts only the long-running services: the jobs profile is for `run`.
[ "${1:-}" = up ] || profiles+=(--profile jobs)
if [ -s "$DEMO_HOME/secrets/tunnel.env" ]; then profiles+=(--profile tunnel); fi
exec docker compose --project-directory "$here" -f "$here/compose.yml" ${profiles[@]+"${profiles[@]}"} "$@"
