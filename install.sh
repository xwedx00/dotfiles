#!/bin/bash
# Install the x00 setup on top of an Omarchy (4.6+, Hyprland Lua config) system.
#
#   ./install.sh            install (backs up anything it replaces)
#   ./install.sh --dry-run  show what would be copied, change nothing
#
# Copies every file in MANIFEST into $HOME. Existing files are backed up to
# ~/.local/state/x00-dotfiles/backup-<timestamp>/ first. Copies, not symlinks:
# the Omarchy shell rewrites shell.json in place, which would break a symlink.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

dry=0
[[ ${1:-} == "--dry-run" ]] && dry=1

if ! command -v omarchy >/dev/null; then
  echo "This setup sits on top of Omarchy (https://omarchy.org). Install Omarchy first." >&2
  exit 1
fi

backup="$HOME/.local/state/x00-dotfiles/backup-$(date +%Y%m%d-%H%M%S)"
say() { printf '\033[1;32m▸\033[0m %s\n' "$*"; }

say "Copying configs"
while read -r repo live; do
  [[ -z ${repo:-} || $repo == \#* ]] && continue
  dest="$HOME/$live"
  if (( dry )); then
    echo "  $repo -> ~/$live"
    continue
  fi
  if [[ -e $dest ]]; then
    mkdir -p "$backup/$(dirname "$live")"
    cp -a -- "$dest" "$backup/$live"
    rm -rf -- "$dest"
  fi
  mkdir -p -- "$(dirname "$dest")"
  cp -a -- "$repo" "$dest"
  echo "  ~/$live"
done < MANIFEST
(( dry )) && exit 0
[[ -d $backup ]] && say "Backups of replaced files: $backup"
chmod +x "$HOME"/.local/bin/x00-* "$HOME"/.config/omarchy/hooks/*/*

say "Packages"
# packages.add / packages.remove: what x00 adds to and drops from Omarchy.
list() { sed 's/#.*//' "$1" | awk 'NF'; }
repo=() aur=()
while read -r name kind; do
  [[ $kind == aur ]] && aur+=("$name") || repo+=("$name")
done < <(list packages.add)
omarchy pkg add "${repo[@]}"
(( ${#aur[@]} )) && { omarchy pkg aur add "${aur[@]}" || echo "  (AUR unreachable: install ${aur[*]} later)"; }
read -ra drop < <(list packages.remove | tr '\n' ' ')
omarchy pkg drop "${drop[@]}"
mise install >/dev/null 2>&1 || true   # gh and other tools in ~/.config/mise

say "Launcher: Omarchy's web apps and app entries x00 doesn't use"
omarchy webapp remove all >/dev/null 2>&1 || true
keep=" foot.desktop Game Vibes.desktop omarchy-browser.desktop omarchy-launch-editor.desktop omarchy-terminal.desktop "
for entry in /usr/share/omarchy/applications/*.desktop; do
  name=${entry##*/}
  [[ $keep == *" $name "* ]] || rm -f "$HOME/.local/share/applications/$name"
done

say "Defaults and toggles"
omarchy default editor code >/dev/null 2>&1 || true
xdg-mime default org.kde.dolphin.desktop inode/directory
toggles="$HOME/.local/state/omarchy/toggles"
mkdir -p "$toggles/hypr"
for t in window-opaque corners-rounded; do   # opaque windows, rounded corners
  cp -n "${OMARCHY_PATH:-/usr/share/omarchy}/default/hypr/toggles/$t.lua" "$toggles/hypr/"
done
touch "$toggles/screensaver-off"   # no screensaver
# Shell text size 11 (Omarchy's [font] base-size; x00-bar-tint owns [bar]).
grep -q '^\[font\]' "$HOME/.config/omarchy/shell.toml" 2>/dev/null ||
  printf '\n[font]\nbase-size = 11\n' >>"$HOME/.config/omarchy/shell.toml"
# Terminal font size 8 (Omarchy ships 9).
sed -i 's/^font-size = .*/font-size = 8/' "$HOME/.config/ghostty/config" 2>/dev/null || true
sed -i 's/^font=\(.*\):size=[0-9]*/font=\1:size=8/' "$HOME/.config/foot/foot.ini" 2>/dev/null || true
sed -i 's/^size = [0-9]*$/size = 8/' "$HOME/.config/alacritty/alacritty.toml" 2>/dev/null || true
grep -q '^font_size' "$HOME/.config/kitty/kitty.conf" 2>/dev/null ||
  printf '\nfont_family JetBrainsMono Nerd Font\n\nfont_size 8.0\n' >>"$HOME/.config/kitty/kitty.conf"
# git identity (public on every commit) and gh as the credential helper.
[[ -n $(git config --global user.name || true) ]] || git config --global user.name xwedx00
[[ -n $(git config --global user.email || true) ]] || git config --global user.email xwedx00@protonmail.com
command -v gh >/dev/null && gh auth status >/dev/null 2>&1 && gh auth setup-git || true

say "File manager: Dolphin + KDE Save/Open dialogs"
mkdir -p "$HOME/.config/menus"
ln -sf /etc/xdg/menus/arch-applications.menu "$HOME/.config/menus/applications.menu"
kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
"$HOME/.local/bin/x00-kde-theme"
systemctl --user restart xdg-desktop-portal >/dev/null 2>&1 || true

say "Services and shell plugins"
systemctl --user daemon-reload
systemctl --user enable --now x00-cleanup-caches.timer x00-battery-log.timer x00-bar-tint.path
export OMARCHY_SHELL_IPC_TIMEOUT=20s
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
for id in x00.spotify x00.power x00.tray x00.menu-button x00.image-picker x00.notifications x00.notification-center x00.wallhaven; do
  omarchy plugin enable "$id" >/dev/null 2>&1 || echo "  (enable $id from the bar settings if it didn't appear)"
done
hyprctl reload >/dev/null 2>&1 || true

say "Optional extras"
if [[ ! -s $HOME/.config/x00/wallhaven.key ]]; then
  read -r -s -p "  Wallhaven API key for x00-wall (Enter to skip; needed for NSFW): " key; echo
  if [[ -n $key ]]; then
    (umask 077; mkdir -p "$HOME/.config/x00"; printf '%s\n' "$key" >"$HOME/.config/x00/wallhaven.key")
  fi
fi
if command -v code >/dev/null && [[ -z $(git config --global core.editor || true) ]]; then
  git config --global core.editor "code --wait"
fi

if command -v gum >/dev/null && [[ $(omarchy boot backend 2>/dev/null) == limine ]] &&
   gum confirm "Brand the boot menu and splash x00, kept after every update and at shutdown? (needs sudo)"; then
  ./system/install-system.sh
fi

say "Done. Log out and back in once so everything starts fresh."
