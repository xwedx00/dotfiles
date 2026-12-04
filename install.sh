#!/bin/bash
# Install the x00 setup on top of an Omarchy (4.5+, Hyprland Lua config) system.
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
chmod +x "$HOME"/.local/bin/x00-*

say "Packages"
command -v aether >/dev/null || sudo pacman -S --needed aether   # Omarchy's theme generator

say "Services and shell plugins"
systemctl --user daemon-reload
systemctl --user enable --now x00-cleanup-caches.timer x00-battery-log.timer x00-bar-tint.path
export OMARCHY_SHELL_IPC_TIMEOUT=20s
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
for id in x00.spotify x00.power x00.tray x00.menu-button x00.image-picker; do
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
if command -v gum >/dev/null && gum confirm "Use the x00 logo on the boot splash and login screen? (needs sudo)"; then
  # Colours follow the active Omarchy theme (background + foreground).
  colors="$HOME/.local/state/omarchy/current/theme/colors.toml"
  bg=$(sed -n 's/^background *= *"\(#[0-9A-Fa-f]\{6\}\)".*/\1/p' "$colors" | head -1)
  fg=$(sed -n 's/^foreground *= *"\(#[0-9A-Fa-f]\{6\}\)".*/\1/p' "$colors" | head -1)
  omarchy plymouth set "${bg:-#000000}" "${fg:-#ffffff}" "$HOME/.config/x00/branding/x00-logo.png"
fi

say "Done. Log out and back in once so everything starts fresh."
