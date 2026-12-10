#!/usr/bin/env bash
# Installs the Ubuntu system settings Home Manager cannot manage: OOM protection and zram swap.
set -euo pipefail

machine="${1:-$(hostname -s)}"
repo="$(cd "$(dirname "$0")/.." && pwd)"
src="$repo/flake/home-manager/x86_64-linux/$machine/system"

if [[ ! -d "$src" ]]; then
  echo "No Ubuntu system config at $src" >&2
  exit 1
fi

sudo apt-get install -y earlyoom systemd-oomd systemd-zram-generator

sudo install -D -m 644 "$src/earlyoom" /etc/default/earlyoom
sudo install -D -m 644 "$src/zram-generator.conf" /etc/systemd/zram-generator.conf
sudo install -D -m 644 "$src/oomd.conf" /etc/systemd/oomd.conf.d/devbox.conf
sudo install -D -m 644 "$src/user-slice-oomd.conf" /etc/systemd/system/user.slice.d/oomd.conf
sudo install -D -m 644 "$src/user-manager-slice-oomd.conf" /etc/systemd/user/slice.d/oomd.conf
sudo install -D -m 644 "$src/sysctl-memory.conf" /etc/sysctl.d/99-memory.conf

sudo sysctl --system >/dev/null
sudo systemctl daemon-reload
sudo systemctl restart systemd-zram-setup@zram0.service
sudo systemctl enable --now systemd-oomd.service earlyoom.service
sudo systemctl restart systemd-oomd.service earlyoom.service
systemctl --user daemon-reload

swapon --show
oomctl | head -20
