# AGENTS.md — working on the x00 setup

A guide for AI coding agents (and humans) changing this machine or this repo.
Read it before editing anything.

## What this is

- **Base:** Omarchy 4.6 on Arch Linux. Hyprland 0.57 with a **Lua** config.
  The bar, panels and notifications are one Quickshell process (`omarchy-shell`).
- **Hardware it was tuned on:** HP EliteBook 830 G7, i5-10310U, Intel UHD
  (Comet Lake GT2), 1920×1080 60 Hz at scale 1.25.
- **This repo** holds only the user-owned overrides. Omarchy itself lives in
  `/usr/share/omarchy` and is updated by its package.

## Golden rules

1. **Never edit `/usr/share/omarchy/`.** Reading it is encouraged; that's how
   you learn what to override. Package updates overwrite it.
2. **The live system is the source of truth.** Change files in `$HOME`, verify
   on the machine, then run `./capture.sh`, review `git diff`, and commit.
   Never edit the repo copy first.
3. **Secrets and personal data never enter the repo.**
   - Wallhaven API key: `~/.config/x00/wallhaven.key` (mode 600) and
     `~/.config/aether/wallhaven.json`. Neither is in `MANIFEST`.
     `capture.sh` aborts if the key appears anywhere in the repo.
   - `capture.sh` replaces the world-clock cities, people and coordinates in
     `shell.json` with neutral examples. Keep that scrub if you touch it.
   - Screenshots: stage them on an empty workspace. Check every image for
     notifications, chats, browser tabs and process lists before committing.
4. **Measure performance.** The shell must idle near 0% CPU. A bar visualizer
   once cost ~70% of a core and was removed. Measure with `/proc/<pid>/stat`
   deltas, not by eye.
5. **Everything goes into this repo, even the smallest change.** The owner
   uses it as the documentation of the whole setup: handed this repo on a
   new machine, an agent must rebuild it as it is now. A package added or
   removed goes in `packages.add` / `packages.remove`; a file in `MANIFEST`;
   a setting made by a command (`omarchy default`, `xdg-mime`, a toggle,
   `git config`) as a step in `install.sh`; anything root in `system/`
   (`install-system.sh`). After any change: `./capture.sh`, then check
   nothing is left out (`git status`, and diff the live file against
   `/usr/share/omarchy/config/` for files Omarchy seeded).
6. **Ask before anything outward-facing or destructive:** pushing this public
   repo, uninstalling packages, deleting user files (prefer `gio trash`).

## Where things live (see `MANIFEST` for the full map)

| Live path | Purpose |
| --- | --- |
| `~/.config/hypr/hyprland.lua` | Loads Omarchy inside a `pcall`: if its files are missing (a reload mid-update), a few safe binds and `x00-hypr-recover` instead of Hyprland's emergency mode, whose `Super+M` quits the session. Check changes with `Hyprland --verify-config`. Render scheduling, Smooth mode blur hook, Chromium → workspace 2 |
| `~/.config/hypr/bindings.lua` | Every shortcut change, commented with what it replaced |
| `~/.config/hypr/input.lua` | Natural scrolling; Windows-style right click (`clickfinger_behavior = false`: bottom-right corner) |
| `~/.config/hypr/autostart.lua` | Update prompt at login; startup apps: Claude → 1, Chromium → 2, WhatsApp Web → 3, Spotify → 5. The rules are set on every config load because the titlebar plugin reloads the config right after login, which drops anything set in `hyprland.start` |
| `~/.local/share/dbus-1/services/org.gnome.Nautilus.service` | Starts Files without portals of its own. Without it the login stalls 25 s: `xdg-desktop-portal` waits for Nautilus (file dialogs), which asks that same portal, and the shell waits for both, so its startup cover (the x00 logo) comes up late, over the open apps. Check: `systemd-analyze --user blame` |
| `~/.config/claude-desktop-flags.conf` | `--password-store=gnome-libsecret`: without it Claude can't save its sign-in tokens on Hyprland and opens a half-drawn sign-in window at every start |
| `~/.config/omarchy/shell.json` | Bar layout, idle (screensaver/lock), dock pins |
| `~/.config/omarchy/extensions/omarchy-menu.jsonc` | Menu relabels/hides |
| `~/.config/omarchy/branding/*.txt` | x00 art for About and the screensaver |
| `~/.config/omarchy/plugins/x00-spotify/` | Spotify bar widget + F17 panel |
| `~/.config/omarchy/plugins/x00.power/` | Clone of Omarchy's battery panel: x00 graphs, then below the power profile three dropdowns (`X00Section`: Screensaver, Screen & sleep, Performance) with step sliders (`X00StepSlider`, applied on release). The card scrolls (`Flickable` + `WheelScroll`) |
| `~/.config/omarchy/plugins/x00.tray/` | Clone of the tray: always expanded, Claude icon left-click → menu |
| `~/.config/omarchy/plugins/x00.image-picker/` | Clone of the image picker. Only in the background picker (dirs include `current/theme/backgrounds`): heart on each card (`H`), Wallpapers/Favorites buttons (`F`), Dislike (`D`), My tags (`T`/`B`), and under them the selected wallpaper's uploader and tags as chips (click: block, right-click: favourite, Shift/middle-click: block the keyword). Calls `x00-wall-fav` and `x00-wall-tags`; text from wallhaven is `Text.PlainText`. The picker opens nothing if the QML fails to load: check `journalctl --user` for `ImagePicker.qml` after edits (e.g. "Property value set multiple times"). Theme picker and other pickers unchanged. All edits are marked `x00:` |
| `~/.config/omarchy/plugins/x00.notifications/` | Clone of the notification daemon (replaces `omarchy.notifications`). `durationFor` returns 5000 ms for every urgency; history is the queue (300 items, 7 days, `Store.js`). Extra IPC on target `notifications`: `forget <key>`, `forgetApp <app>`, `forgetAll`. Edits marked `x00:` |
| `~/.config/omarchy/plugins/x00.notification-center/` | Bell after the clock (bar center) and its panel. Reads the queue from `~/.local/state/omarchy/notifications/history.json` and removes from it only through the daemon's `forget*` IPC. Saved, snoozed, last-seen and collapsed groups live in `~/.local/state/x00/notification-center.json`. A single timer re-posts due snoozes with `notify-send`. Pure helpers in `Model.js`; all text is `Text.PlainText` and commands are argv lists. IPC target `x00.notification-center`: `open`, `close`, `toggle`, `counts`, `save <key>`, `snoozeFor <key> <15m\|1h\|3h\|tonight\|tomorrow>` |
| `~/.config/omarchy/plugins/x00.wallhaven/` | The Wallhaven app: a `panel` plugin whose `App.qml` owns a `FloatingWindow` (same contract as `omarchy.dev-gallery`: `open(payload)`, `close()`, `shell.hide(id)`). Summon: `omarchy-shell shell summon x00.wallhaven '{}'`; payload `{"page":"dry\|history\|hearted\|taste\|balance","run":true,"mode":"nsfw","words":"…"}` (useful for screenshots: there's no click tool). Launcher entry `~/.local/share/applications/x00-wallhaven.desktop`, key `Super+Alt+W`. All data via `x00-wall-tags` (`show`, `prefs`, `stats`, `history`, `favs`, `simulate`) and `x00-wall` (`X00_WALL_TRACE` dry runs, `wallhaven:<id>`). Edits need `omarchy restart shell`. |
| `~/.local/bin/x00-files-setup` | GNOME Files (Nautilus, replaces Folio) set up like Explorer, all gsettings: list view, columns Name/Date modified/Type/Size, expandable folders, detailed dates, Delete permanently; localsearch (its indexer, a hard dependency) masked with no folders and full-text search off; the GTK file-chooser list settings; `xdg-mime` default. Run by install.sh, safe to re-run |
| `~/.config/xdg-desktop-portal/hyprland-portals.conf` + `system/nautilus.portal` | `FileChooser=nautilus;gtk`. Nautilus 47+ serves `org.freedesktop.impl.portal.FileChooser` itself on `org.gnome.Nautilus` (D-Bus activated); `xdg-desktop-portal-gnome` only forwards to it and refuses to run outside GNOME Shell ("Non-compatible display server, exposing settings only"), so it's not installed: `nautilus.portal` in `/usr/local/share/xdg-desktop-portal/portals/` (installed by install.sh, sudo) points the portal straight at Nautilus. Chromium and Electron use the portal by default. Restart with `systemctl --user restart xdg-desktop-portal`. Dialogs are class `org.gnome.Nautilus` like normal windows: they float by `initial_title` (a Files window opens as "Loading…", a dialog with its own title), rules in `looknfeel.lua` |
| `~/.local/bin/x00-gtk-theme` + `~/.config/omarchy/hooks/theme-set.d/20-x00-gtk-theme` | On every theme change: writes `~/.config/gtk-4.0/gtk.css` (libadwaita 1.6+ CSS variables: accent, window/view/headerbar/sidebar/card/popover/dialog colours) from `colors.toml`; content on `background`, chrome on `dark_background`. Generated, so not tracked. GTK doesn't reload it in a running app, so it quits an idle Nautilus (no window open) so the next window/dialog starts recoloured |
| `~/.config/omarchy/plugins/x00-menu-button/` | "x00" text button that opens the Omarchy menu |
| `~/.config/x00/branding/make-x00-art.py` | Generates the x00 text art + logo PNG |
| `~/.config/x00/idle.json` | Screen-off / sleep timers (0 = never) |
| `~/.local/bin/x00-*` | Helper scripts (see below) |
| `~/.config/systemd/user/x00-cleanup-caches.*` | Cache trim 3 min after login |

### Helper scripts

| Script | Does |
| --- | --- |
| `x00-wall [sfw\|nsfw\|sketchy\|local\|<file>] [words]` | wallhaven image → `aether --generate` → `omarchy theme set` |
| `x00-wall-looks check <id>` / `scan` | Catches the same picture re-uploaded under another wallhaven id: compares 256-bit difference hashes of thumbnails (cache `~/.local/state/x00/wallhaven-looks.json`, private). The rule is `is_repeat()` |
| `x00-claude-update` / `check` | Installs Claude Desktop from Anthropic's own Linux release when Omarchy's package lags behind. Verifies Release.gpg against the pinned key (fingerprint `31DD…CACE`), then Packages, then the .deb; builds a pacman package from `~/.local/share/x00/claude-desktop/PKGBUILD` with pkgrel 0.1, so Omarchy's build of the same version replaces it. Step 1b of `x00-update-all`; `X00_CLAUDE_REINSTALL=1` rebuilds |
| `x00-wall-sync` (`--json FILE`) | Sends the heart list (files in `~/Pictures/Wallhaven/Favorites`) to the Neon database of the Hearts web app (`apps/wallpapers`): links and details only, never files. Details come from the wallhaven API with the key, cached in `~/.local/state/x00/wallhaven-meta.json`. Connection string in `~/.config/x00/neon.env` (private, mode 600). Unhearted ones are deleted. Runs on every Favorites change (`x00-wall-sync.path`) |
| `x00-update-all` | One confirmation, then `omarchy update -y`, firmware, cleanup, boot branding (`sudo x00-boot-brand`), reboot check |
| `x00-gtk-theme` | Omarchy theme → GTK4/libadwaita colours for GNOME Files and its dialogs (theme-set hook) |
| `x00-files-setup` | GNOME Files settings and the masked indexer (install.sh) |
| `x00-desktop-ready` | Waits until the bar and wallpaper are up and the startup cover is gone. Everything opened at login waits for it |
| `x00-startup-apps` | Opens the four login apps one by one (from `autostart.lua`), after `x00-desktop-ready`; ends the login workspace rules by creating `x00-startup-done` in Hyprland's runtime dir. Log: `$XDG_RUNTIME_DIR/x00-startup-apps.log` |
| `x00-hypr-recover` | Reloads Hyprland until Omarchy's files are back (from `hyprland.lua`) |
| `x00-update-prompt` | Waits for network at login, opens one floating terminal running the above |
| `x00-cleanup-caches [--dry-run]` | Deletes `~/.cache` files unused 14+ days (skips Spotify) |
| `x00-smooth-mode on\|off\|toggle\|status` | Performance profile on battery + blur off; restores on off |
| `x00-screensaver-delay [secs]` | Reads/sets `idle.screensaver` in shell.json |
| `x00-idle-timers [screen-off\|sleep <secs>]` | Reads/sets `~/.config/x00/idle.json` |
| `x00-focus-last` | Focus the previous window (Super+Tab) |
| `x00-wall-history [--list]` | Runs first in `x00-bar-tint.service` on every wallpaper/theme change: hard-links the current wallpaper into `~/.local/share/x00/wallpaper-history` (5 kept, FIFO via `.order`, dedupe by hash and wallhaven id, reuse never reorders, the entry in use before a new one (`.current`) is never evicted; don't order by mtime: hard links share it with Aether's copies), links them as `x00-recent-*` into `~/.config/omarchy/backgrounds/<theme>/` for the double-click picker (skipping ones the theme already shows, never the link in use), and re-themes via `x00-wall` when one is picked. Only ever deletes its own `x00-recent-*` links and history entries. Test in a sandbox `HOME`, not on the live desktop. |
| `x00-wall-tags show\|tag\|word\|user\|share\|prefs\|dislike\|excludes\|check\|pickfav\|picked\|remember` | Your wallhaven taste. Prefs in `~/.config/x00/wallhaven-prefs.json` (blockTags, blockWords, blockUsers, likeTags, likeUsers, likeShare; private, not in the repo), tag/uploader cache `~/.local/state/x00/wallhaven-tags.json` (400 newest), balance state `wallhaven-fav-state.json`, dislikes `wallhaven-disliked`. Keywords: a tag's text in parentheses, else before `:` (\"Rapi (Nikke…)\" → `nikke`), matched as a substring of tag names. |
| `x00-wall-fav toggle\|add\|remove\|status\|current\|dir` | Favourites in `~/Pictures/Wallhaven/Favorites` (hard links, else copies; matched by wallhaven id, then content). `remove` uses `gio trash`. `X00_FAV_DIR` points it at a test folder. `x00-wall-history` re-themes when a favourite is picked. |
| `x00-bar-tint [--dry-run]` | Run by `x00-bar-tint.path` on any change in `~/.local/state/omarchy/current`: measures the top 4% of the wallpaper vs the bar text colour, as a whole and per eighth of the bar (one harsh bright patch is enough); tints with opaque mode + `[bar] background-alpha = 0.5` (lines tagged `# x00-bar-tint` in shell.toml), else restores the normal mode saved in `~/.local/state/x00/bar-mode`. `X00_BAR_TINT_IMAGE=<file>` tests another image. Never screenshot the wallpaper to check it (it may be NSFW); use `--dry-run`. |
| `x00-battery-log` | Run every minute by `x00-battery-log.timer`: `epoch ac percent screen` to `~/.local/state/x00/battery.log` (8 days) |
| `x00-battery-stats` | JSON for the battery panel graphs: UPower charge/rate history, journal suspends and shutdowns, the minute log |

The battery panel graphs are QML `Canvas`es painted once per refresh: on open,
then every 60 s while open. Keep it that way; no animations in the bar.

## Themes reach everything

- `omarchy theme set` (also used by Aether) recolours Omarchy's apps.
- The x00 plugins read `qs.Commons` colours live, so they never hard-code colours.
  Keep it that way.
- fastfetch colours the x00 art from the terminal palette.
- Omarchy recolours the boot splash, login screen and shutdown icon on every
  theme change itself (`omarchy-theme-set-splash`, passwordless for wheel).
- The boot splash and login screen logo is ours too: Omarchy draws "omarchy"
  from `/usr/share/omarchy/default/splash/ui/Logo.qml` (package
  omarchy-settings; the splash is baked into the boot images by the
  `omarchy-splash` mkinitcpio hook). `system/x00-boot-brand` (root) installs
  `system/x00-splash-Logo.qml` (the x00 wordmark as a path from
  `x00.pbm`, same `color`/size interface, centred, five accent bands) over it
  and runs `omarchy-update-boot-splash` to rebuild the images. It refuses if
  Omarchy's `Splash.qml` starts setting anything on `Logo {}` beyond
  id/anchors/size/colour. It runs from `zzz-x00-boot-brand.hook` (pacman,
  PostTransaction, every transaction: an omarchy-settings update restores
  Omarchy's logo), from `x00-boot-theme.service` at shutdown, and from
  x00-update-all; then it calls `x00-boot-theme`. Log:
  `/var/log/x00-boot-brand.log`. Verified by reinstalling omarchy-settings.
  Regenerate the QML if the x00 art changes: `system/make-splash-logo.py`
  (reads `~/.config/x00/branding/x00.pbm`).
- The Limine menu is ours: `system/x00-boot-theme` (→ /usr/local/bin, root)
  renames the "Omarchy" entry and header to x00 and copies the theme colours
  into /boot/limine.conf, then re-enrolls the config checksum
  (`limine-enroll-config`; restores the backup if that fails). It runs from
  `x00-boot-brand` (pacman hook, shutdown service, x00-update-all).
  `TARGET_OS_NAME="x00"` in /etc/default/limine keeps Limine's tools on the
  renamed entry. Check with `sudo x00-boot-theme --dry-run`. Install or
  update with `system/install-system.sh`.
- The default theme is Omarchy **Vantablack**. Restore it after experiments:
  `omarchy theme set vantablack`.

## Testing x00-wall

- Picks come only from wallhaven's past-month top list (`sorting=toplist`,
  `topRange=1M`), a random page and then a random wallpaper, for SFW and NSFW.
- Owner's choice, keep it. SFW key: purity `100` (SFW only), categories `110`
  (general + anime). NSFW key: purity `011` (sketchy + NSFW), categories `111`
  (general + anime + people). `x00-wall sketchy`: purity `010`, categories `111`.
- Never repeats: picked ids go to `~/.local/state/x00/wallhaven-seen` (state,
  not in the repo) and are filtered out; up to 8 random pages are tried for an
  unseen one. Dry runs don't record. Going back on purpose is the history
  picker's job.
- Downloads go to `~/Pictures/Wallhaven` (newest 40 `wallhaven-*` kept; `Favorites/` inside is never pruned).
- `X00_WALL_DRY=1 x00-wall sfw|nsfw` prints the pick (page/id) and changes
  nothing. Use it to test search without downloading or applying.
- SFW: run `x00-wall sfw <words>` on an empty workspace with notifications
  silenced (`omarchy-shell notifications toggleDnd`), screenshot, review, then
  restore Vantablack.
- NSFW: test **privately only**. Query the API, download into a temp dir,
  `aether --generate <img> --no-apply --output <tmp>/out` (create `out` first),
  check `colors.toml`, then delete everything. Never apply it to the screen,
  view it, or add it to the repo.

## How to verify changes

```bash
hyprctl reload && hyprctl configerrors          # Hyprland Lua: must print nothing
omarchy plugin validate ~/.config/omarchy/plugins/<dir>
omarchy restart shell                            # after plugin edits (see pitfalls)
omarchy menu keybindings --print                 # what's actually bound
bash -n ~/.local/bin/x00-*                       # script syntax
quickshell log -i <instance> -t 300 | grep -iE 'x00|TypeError|ReferenceError'
```

## Pitfalls learned the hard way

- **Lua Hyprland:** `hyprctl keyword` does not work. Use
  `hyprctl eval 'hl.config({...})'` for live changes and
  `hyprctl dispatch '<Lua dispatcher>'` (for example `hl.dsp.focus({ window = "address:0x…" })`).
- **Don't probe dispatchers blindly.** `hl.dsp.dpms()` toggled the screen off.
  `hl.dsp.window.kill()` force-kills the active window, so test it only on a
  throwaway window and check focus first.
- **Testing the picker:** it shows the real wallpaper behind it and history thumbnails, which may be NSFW. Point `omarchy-menu-images` at a test folder whose path contains `omarchy/current/theme/backgrounds` with stock images, set a stock image live with `omarchy-shell -q background set`, screenshot on empty workspace 8 with DND, then restore. Drive it with `wtype`.
- **Plugin QML is cached.** The shell notices edits ("Local plugin changed")
  but keeps the loaded panel; run `omarchy restart shell` to see a change.
- **IPC timeout:** `omarchy plugin clone/enable` and `omarchy bar set` can
  exceed the default 2 s IPC timeout and half-apply. Prefix
  `OMARCHY_SHELL_IPC_TIMEOUT=20s`.
- **Menu extension overrides merge** with Omarchy's row
  (`/usr/share/omarchy/default/omarchy/omarchy-menu.jsonc`): set only the
  fields you change, e.g. `"update.omarchy": {"label": "x00"}`.
- **Preinstalled shortcuts** are switched off by
  `~/.local/state/omarchy/preinstalls-removed`. Check what's live with
  `omarchy menu keybindings --print`, not the default binding files.
- **Aether refuses images over 40 MP** (or over 16384 px a side, or 50 MB):
  "unsafe image dimensions". wallhaven top lists contain such uploads, so
  `x00-wall` filters on the API's `dimension_x/y` and `file_size` before
  picking.
- **wallhaven search facts (tested):** `-"multi word"` exclusions work, `id:N` can't be combined with anything, `-@user` does NOT work (garbles the query), `like:<id>` works but returns few results, aliases aren't searched. So blocked uploaders and per-pick tag checks are client-side (`x00-wall-tags check`, one `/w/<id>` call per candidate, max 6 a page; limit is 45 calls/min).
- **Dry-run trace:** `X00_WALL_DRY=1 X00_WALL_TRACE=<file> x00-wall <mode> [words]` appends JSON lines: `start`, `route` (x00-wall-tags pickfav: roll, share, turn order, why), `hearts`, `search` (q, args, total, last_page), `page` (results, unseen), `check` (ok, why), `fallback`, `pick` (id, url, thumb). Dry runs take no lock and record nothing except blocked candidates (added to the seen list). Every real wallhaven pick is logged in `~/.local/state/x00/wallhaven-history.jsonl` (`{id, ts, mode, how}`); `x00-wall-tags history` merges it with the seen list (older picks, `how: earlier`).
- **Favourite balance:** `pickfav` leads with a favourite on `likeShare`% (25) of picks that follow a normal one, never two in a row, longest-unused first (about 1 pick in 5 overall). Favourite searches sort by `favorites`; nothing new left → normal toplist pick.
- **x00-wall retries once silently** (fresh pick) on any failure; only the
  second failure notifies. It runs from `main()`, so editing the script can't
  break a run in progress (bash reads scripts as it goes).
- **Aether's CLI never sends the wallhaven API key,** so NSFW search returns SFW.
  `x00-wall` calls the API itself, with the key in an `X-API-Key` header.
- **`pgrep -f` matches its own shell.** Use `pgrep -f "[p]attern"` or exact names.
- **Third-party bar widgets get a facade `bar`,** not the real bar. No
  `barHidden` and no first-party services. Clone first-party plugins with
  `omarchy plugin clone <id>` rather than reaching into them.
- **Reinstalling or updating `omarchy-settings` revokes temporary sudo**
  (`05-omarchy-passwordless-revoke.hook`). Do root work first.
- **`system/install-system.sh` must run as the user, not with sudo:** it
  reads the user's theme. It refuses root.
- **Dolphin was tried and dropped** (owner disliked its UI); KDE's portal
  pulled in plasma-workspace (~190 packages). Don't bring it back.
- **GNOME Files under `uwsm-app` stays attached** to the calling shell; detach
  with `setsid -f` when launching from a script. `nautilus -q` quits the
  background instance (closes its windows too: check `hyprctl clients` first).
- **Testing the Save dialog:** call `org.freedesktop.portal.FileChooser.SaveFile`
  over D-Bus from Python (Gio), holding the connection for the Response, as
  `omarchy-file-select` does for OpenFile. Close it with
  `hyprctl dispatch 'hl.dsp.window.close({ window = "title:…" })'`.
- **Spotify runs natively on Wayland** via `~/.config/spotify-flags.conf`; its
  window class is lowercase `spotify`.

## Adding something new

1. Find the stock behaviour in `/usr/share/omarchy` (bindings, helpers, plugins).
2. Override it in the matching user file. Comment what it replaced and why.
3. Verify (above). Measure CPU if it runs in the background.
4. New file? Add a line to `MANIFEST`.
5. `./capture.sh` → review `git diff` → commit.
