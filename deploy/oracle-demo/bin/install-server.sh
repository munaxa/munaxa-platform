#!/usr/bin/env bash
# The server's first boot (Oracle cloud-init user data), on Ubuntu 24.04 for ARM: Docker, this
# repository, the images and the whole demo. Also safe to run again by hand (Oracle Run Command).
#
# Nothing listens on the internet: the network's security list has no inbound rule at all, and the
# demo is reached only through the Cloudflare tunnel, which connects outwards.
set -euo pipefail
exec > >(tee -a /var/log/munaxa-demo-install.log) 2>&1
export DEBIAN_FRONTEND=noninteractive
repo=/opt/munaxa-platform
DEMO_HOME=/srv/munaxa-demo

echo "== $(date -u +%FT%TZ) packages"
apt-get update -q
apt-get upgrade -yq
apt-get install -yq docker.io docker-compose-v2 git curl jq unattended-upgrades
systemctl enable --now docker unattended-upgrades

# A small swap file: twelve products on 12 GB have little headroom while images load.
if [ ! -e /swapfile ]; then
  fallocate -l 4G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >>/etc/fstab
fi

echo "== $(date -u +%FT%TZ) repository"
if [ -d "$repo/.git" ]; then git -C "$repo" pull -q --ff-only; else git clone -q --depth 1 https://github.com/munaxa/munaxa-platform.git "$repo"; fi
demo="$repo/deploy/oracle-demo"

echo "== $(date -u +%FT%TZ) images"
DEMO_HOME_OVERRIDE="$DEMO_HOME" "$demo/bin/fetch-images.sh"

echo "== $(date -u +%FT%TZ) demo"
DEMO_HOME_OVERRIDE="$DEMO_HOME" "$demo/bin/first-setup.sh"

# Every night: the latest images (the release is rebuilt from each product's main at 01:23 UTC),
# then any new migrations, then the services again. A failed step leaves the running demo as it was.
cat >/etc/systemd/system/munaxa-demo-update.service <<EOF
[Unit]
Description=Update the Munaxa demo to the latest images
After=docker.service
[Service]
Type=oneshot
Environment=DEMO_HOME_OVERRIDE=$DEMO_HOME
ExecStart=/usr/bin/git -C $repo pull -q --ff-only
ExecStart=$demo/bin/update.sh
EOF
cat >/etc/systemd/system/munaxa-demo-update.timer <<'EOF'
[Unit]
Description=Update the Munaxa demo every night
[Timer]
OnCalendar=*-*-* 03:30:00 UTC
RandomizedDelaySec=15m
Persistent=true
[Install]
WantedBy=timers.target
EOF
systemctl daemon-reload
systemctl enable --now munaxa-demo-update.timer
echo "== $(date -u +%FT%TZ) installed"
