#!/usr/bin/env bash
# Moves the running demo to the latest images: load them, run each product's migrations, then
# restart what changed. The demo's data stays; a failed migration stops here, before any restart.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
demo() { "$here/bin/demo.sh" "$@"; }
"$here/bin/fetch-images.sh"
"$here/bin/make-env.sh" >/dev/null
for job in identity-migrate control-migrate work-migrate school-migrate docs-migrate; do
  demo run --rm "$job"
done
demo up -d --remove-orphans
docker image prune -f >/dev/null
