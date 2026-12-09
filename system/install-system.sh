#!/bin/bash
# Install the root-owned x00 pieces (needs sudo once):
#   /usr/local/bin/x00-boot-theme              Limine menu: "x00" name + theme colours
#   /usr/local/bin/x00-boot-brand              the x00 wordmark in the boot splash and
#                                              login screen, then x00-boot-theme
#   /usr/local/share/x00/splash-Logo.qml       that wordmark
#   /etc/pacman.d/hooks/zzz-x00-boot-brand.hook runs x00-boot-brand after every update
#   /etc/systemd/system/x00-boot-theme.service  runs it at every shutdown/reboot
# Then applies it once now, so the next boot already shows it.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
# The desktop user whose theme colours the boot menu (also when run with sudo).
user=${SUDO_USER:-$USER}
[[ $user != root ]] || { echo "Run as your own user (it uses sudo itself)." >&2; exit 1; }

sudo install -Dm 755 x00-boot-theme /usr/local/bin/x00-boot-theme
sudo install -Dm 755 x00-boot-brand /usr/local/bin/x00-boot-brand
sudo install -Dm 644 x00-splash-Logo.qml /usr/local/share/x00/splash-Logo.qml
sudo sed "s|^Exec = /usr/local/bin/x00-boot-brand\$|Exec = /usr/local/bin/x00-boot-brand $user|" zzz-x00-boot-brand.hook |
  sudo install -Dm 644 /dev/stdin /etc/pacman.d/hooks/zzz-x00-boot-brand.hook
sudo sed "s/x00-boot-brand x00\$/x00-boot-brand $user/" x00-boot-theme.service |
  sudo tee /etc/systemd/system/x00-boot-theme.service >/dev/null
sudo systemctl daemon-reload
sudo systemctl enable --now x00-boot-theme.service

echo "Changes to the boot menu and splash:"
sudo /usr/local/bin/x00-boot-brand --dry-run "$user"
sudo /usr/local/bin/x00-boot-brand "$user"
