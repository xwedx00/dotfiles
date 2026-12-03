#!/bin/bash
# Copy the live configs listed in MANIFEST from $HOME into this repo.
#
# The live system is the source of truth: change things on the machine, then
# run ./capture.sh, review `git diff`, and commit.
#
# Personal data is scrubbed on the way in: the world-clock cities, people and
# coordinates in shell.json are replaced with neutral examples.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

while read -r repo live; do
  [[ -z ${repo:-} || $repo == \#* ]] && continue
  src="$HOME/$live"
  if [[ ! -e $src ]]; then
    echo "skip (missing on this machine): ~/$live"
    continue
  fi
  rm -rf -- "$repo"
  mkdir -p -- "$(dirname "$repo")"
  # Folders: copy contents, minus editor backups and caches.
  if [[ -d $src ]]; then
    cp -a -- "$src" "$repo"
    find "$repo" \( -name '*.bak*' -o -name '__pycache__' -o -name '*.pyc' \) -prune -exec rm -rf -- {} +
  else
    cp -a -- "$src" "$repo"
  fi
  echo "captured ~/$live"
done < MANIFEST

# Scrub shell.json: neutral world-clock entries instead of real cities/people.
python3 -I - config/omarchy/shell.json <<'EOF'
import json, sys
p = sys.argv[1]
c = json.load(open(p))
for section in c.get("bar", {}).get("layout", {}).values():
    for entry in section:
        if entry.get("id") == "omarchy.elsewhen":
            entry["cities"] = [
                {"name": "London", "zone": "Europe/London"},
                {"name": "Tokyo", "zone": "Asia/Tokyo"},
            ]
open(p, "w").write(json.dumps(c, indent=2, sort_keys=True, ensure_ascii=False) + "\n")
EOF
echo "scrubbed world-clock cities in config/omarchy/shell.json"

# Secret guard: the wallhaven API key must never reach this (public) repo.
key_file="$HOME/.config/x00/wallhaven.key"
if [[ -s $key_file ]] && grep -rqF --exclude-dir=.git -- "$(<"$key_file")" .; then
  echo "ERROR: your wallhaven API key was found in the repo. Remove it before committing." >&2
  grep -rlF --exclude-dir=.git -- "$(<"$key_file")" . >&2
  exit 1
fi
echo "secret check passed (no wallhaven key in the repo)"
