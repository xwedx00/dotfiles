#!/bin/bash
# Install the root-owned x00 pieces (needs sudo once):
#   /usr/local/bin/x00-boot-theme             Limine menu: "x00" + theme colours
#   /etc/systemd/system/x00-boot-theme.service runs it at every shutdown/reboot
# Then applies it once now, so the next boot already shows it.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

sudo install -m 755 x00-boot-theme /usr/local/bin/x00-boot-theme
sudo sed "s/x00-boot-theme x00\$/x00-boot-theme $USER/" x00-boot-theme.service |
  sudo tee /etc/systemd/system/x00-boot-theme.service >/dev/null
sudo systemctl daemon-reload
sudo systemctl enable --now x00-boot-theme.service

echo "Changes to the boot menu:"
sudo /usr/local/bin/x00-boot-theme --dry-run "$USER"
sudo /usr/local/bin/x00-boot-theme "$USER"
