#!/usr/bin/env bash
# Downloads the demo images for this machine's processor from the `oracle-demo-images` pre-release
# (.github/workflows/oracle-demo-images.yml), checks each file against SHA256SUMS.txt from the same
# release, and loads it into Docker as munaxa-demo/<name>:latest. Public files: no login, no token.
#
#   bin/fetch-images.sh            every image
#   bin/fetch-images.sh work-api   only the ones named
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config/demo.conf
. "$here/config/demo.conf"

case "$(uname -m)" in
  aarch64 | arm64) arch=arm64 ;;
  x86_64 | amd64) arch=amd64 ;;
  *) echo "fetch-images: no images for $(uname -m)" >&2; exit 1 ;;
esac

all=(identity-api identity-migrate control-api control-migrate control-portal work-api work-migrate
  work-admin work-employee-portal work-manager-portal docs-api docs-web docs-migrate docs-antivirus
  school-api school-migrate school-admin)
names=("$@")
[ ${#names[@]} -gt 0 ] || names=("${all[@]}")

base="https://github.com/$IMAGE_REPO/releases/download/$IMAGE_RELEASE"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsSL --retry 4 "$base/SHA256SUMS.txt" -o "$tmp/SHA256SUMS.txt"
curl -fsSL --retry 4 "$base/SOURCES.txt" -o "$tmp/SOURCES.txt"
for name in "${names[@]}"; do
  file="$name-$arch.tar.gz"
  echo "fetch-images: $file"
  curl -fsSL --retry 4 "$base/$file" -o "$tmp/$file"
  (cd "$tmp" && grep " $file\$" SHA256SUMS.txt | sha256sum -c --status) \
    || { echo "fetch-images: $file does not match SHA256SUMS.txt; nothing loaded" >&2; exit 1; }
  gunzip -c "$tmp/$file" | docker load -q
  rm -f "$tmp/$file"
done
mkdir -p "${DEMO_HOME_OVERRIDE:-$DEMO_HOME}"
cp "$tmp/SOURCES.txt" "${DEMO_HOME_OVERRIDE:-$DEMO_HOME}/IMAGE-SOURCES.txt"
echo "fetch-images: loaded. Built from:"
grep " $arch " "$tmp/SOURCES.txt"
