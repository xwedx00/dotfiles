<div align="center">

<img src="assets/x00-banner.png" alt="x00" width="420">

### dotfiles · v2

**Omarchy · Hyprland · Quickshell · Aether**

![Omarchy](https://img.shields.io/badge/Omarchy-4.6-1a1a1a?style=flat-square)
![Hyprland](https://img.shields.io/badge/Hyprland-0.57%20(Lua)-1a1a1a?style=flat-square&logo=hyprland)
![Arch](https://img.shields.io/badge/Arch-Linux-1a1a1a?style=flat-square&logo=archlinux)
![License](https://img.shields.io/badge/license-MIT-1a1a1a?style=flat-square)

</div>

<br>

![desktop](assets/screenshots/vantablack/about.png)

<div align="center"><sub>Omarchy Vantablack · About with the x00 mark (it glows live) · Spotify in the bar</sub></div>

<br>

<table>
  <tr>
    <td><img src="assets/screenshots/vantablack/menu.png" alt="Omarchy menu"></td>
    <td><img src="assets/screenshots/vantablack/spotify-panel.png" alt="Spotify panel"></td>
  </tr>
  <tr>
    <td align="center"><sub>Omarchy menu</sub></td>
    <td align="center"><sub>Spotify panel on <code>F17</code></sub></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/vantablack/battery-panel.png" alt="battery panel"></td>
    <td><img src="assets/screenshots/vantablack/update-prompt.png" alt="update prompt"></td>
  </tr>
  <tr>
    <td align="center"><sub>battery panel: 24 h + session graphs, power profile</sub></td>
    <td align="center"><sub>the one-prompt updater at login</sub></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/vantablack/desktop.png" alt="terminals"></td>
    <td><img src="assets/screenshots/vantablack/battery-settings.png" alt="battery panel settings"></td>
  </tr>
  <tr>
    <td align="center"><sub>fastfetch · the shortcut config</sub></td>
    <td align="center"><sub>dropdowns and sliders below the power profile</sub></td>
  </tr>
</table>

<br>

## ✦ The rice

|                 |                                                                    |
| --------------- | ------------------------------------------------------------------ |
| **Base**        | [Omarchy](https://omarchy.org) 4.6 on Arch Linux                   |
| **WM**          | Hyprland 0.57, Lua config                                          |
| **Bar / shell** | Omarchy shell (Quickshell) + eight custom plugins                  |
| **Theme**       | Generated from the wallpaper by [Aether](https://github.com/omacom/aether) |
| **Wallpapers**  | [wallhaven](https://wallhaven.cc), one keypress away               |
| **Terminal**    | foot                                                               |
| **Browser**     | Chromium (ships with Omarchy)                                      |
| **Editor**      | VS Code                                                            |
| **Music**       | Spotify, native Wayland, controlled from the bar                   |
| **Files**       | GNOME Files, lean, also every app's Save/Open dialog               |
| **Boot**        | x00 logo on the boot splash and login screen, Limine menu named x00, all in the theme's colours |

<br>

## ✦ Features

**Spotify in the bar.** Album art and the song name, fixed width so nothing shifts when the track changes. `F17` opens a keyboard panel: `←/→` track, `↑` repeat, `↓` shuffle, `Space` play/pause. Press `F17` twice to bring up the app; if Spotify isn't running it starts quietly on workspace 5 (or the next empty one).

**A Wallhaven app.** "Wallhaven" in the app launcher (or `Super+Alt+W`) opens one window for all of it. **Now** shows the wallpaper on screen with its creator and tags, plus Heart, Dislike and New SFW/NSFW. **Dry run** makes a pick that changes nothing and shows every decision: the route (favourite or top list, the roll and why), the query, how many wallpapers and pages, the page it opened, every check, and the pick, which you can then use. **History** has every wallpaper x00-wall ever showed, with thumbnails. **Hearted** shows your favourites. **Taste** lists blocked tags, keywords and creators, favourite tags and followed creators, and lets you add keywords and creators by name. **Balance** has the favourite share slider, the numbers and a pick simulator.

**Wallpapers that learn your taste.** Double-click the desktop: under the picker, the selected wallpaper's creator and wallhaven tags. Click a tag to block it, right-click to make it a favourite, Shift+click to block its keyword (one click on any Nikke tag blocks every Nikke character). **Dislike** (`D`) means it never comes back, and a new one comes if it was on screen. **My tags** (`T`) lists everything you blocked or favourited. New wallpapers never repeat and never carry a blocked tag, keyword or creator; about one in five starts from a favourite tag, creator or wallpapers like your hearted ones, never two in a row, so the rest stays a fresh random pick.

**A notification center after the clock.** Every popup, critical ones too, leaves after 5 seconds and waits in the queue. The bell shows how many arrived since you last looked (right-click toggles do not disturb). The panel groups the queue by app, newest first, with tabs for **Queue**, **Saved** and **Snoozed**. Each notification can be opened (focuses the app's window), **saved for later**, **snoozed** (15 minutes, 1 hour, 3 hours, this evening or tomorrow morning; it comes back as a fresh popup), copied or dismissed; a whole app's group, or a whole tab, clears in one click. Search with `/`, and drive it all from the keyboard: `j/k`, `Enter`, `s`, `z`, `c`, `x`, `d`, `1/2/3`. The queue keeps 300 notifications for up to 7 days.

**A battery panel that does more.** Two graphs: your charge over the last 24 hours, and the current (or last) unplugged session. Alongside them: level then → now, screen-on vs screen-off time, time asleep or powered off, drain per awake hour, average/peak/live watts, voltage and battery health. Built from UPower's history, the journal and a ~35 ms once-a-minute logger, and drawn only while the panel is open. Below the power profile, three dropdowns keep the rest out of the way, each showing its current state when closed: **Screensaver** (on/off and a slider for when it starts), **Screen & sleep** (Stay awake, plus sliders for screen-off and sleep), and **Performance** (**Smooth mode**: performance profile on battery and no glass blur, for butter-smooth scrolling on an Intel UHD iGPU). The card scrolls when it's taller than the screen. Timers never change with the power profile.

**Hearts on the web.** Every hearted wallpaper is mirrored, as links, to a Neon database behind a small Next.js app on Cloudflare Workers ([`apps/wallpapers`](apps/wallpapers)): a picker-style grid and a full-screen viewer you swipe through. It works on phones and installs as an app (PWA). `x00-wall-sync` runs on every heart or unheart.

**Wallpaper → whole theme.** `Super+Shift+W` pulls a random wallpaper from wallhaven's **top list of the past month** and Aether turns it into a full Omarchy theme: terminal, bar, Hyprland borders, btop, VS Code, Discord (Vencord) and more. OKLab median-cut extraction in `normal` mode, with a readability pass. SFW draws only SFW wallpapers from the General and Anime categories; `Super+Shift+Alt+W` is the NSFW variant: sketchy and NSFW wallpapers from all three categories. It never repeats: every wallpaper it has shown is remembered and skipped from then on, and so is the same picture re-uploaded under another id. If a pick fails (network, or an image too big for Aether), it quietly tries once more before telling you.

**One-prompt maintenance.** After login, once the network is up, a single floating window asks whether to update. Yes runs pacman `-Syu`, AUR, Omarchy migrations, mise tools (bumped to their newest release, past the pinned version, with npm and global npm packages after them) and firmware, plus Claude Desktop straight from Anthropic's signed release when Omarchy hasn't packaged the latest yet, then cleans orphans, the package cache, AUR build dirs, old tool versions and old logs. Unused caches are also trimmed a few minutes after every login.

**Your last 5 wallpapers, one double-click away.** Double-click the empty desktop and Omarchy's picker shows the theme's own backgrounds plus the last 5 wallpapers you used, SFW or NSFW. Pick one and the whole theme comes back with it. First in, first out: picking an old one never reshuffles the list, and the wallpaper you were just using is never the one pushed out. Stored as hard links (no extra space); Omarchy's own wallpapers are never touched.

**Favourites, one heart away.** The same picker has a heart on every wallpaper: click it (or press `H`) and the wallpaper is kept for good in `~/Pictures/Wallhaven/Favorites`. The **Favorites** button (or `F`) shows only those; pick one and its theme comes back too. Hearts match by content and wallhaven id, so a wallpaper is hearted wherever it shows up. Downloads themselves land in `~/Pictures/Wallhaven` (newest 40 kept).

**A bar you can always read.** Whenever the wallpaper or theme changes, the strip behind the bar is measured (never shown): if it's too close in brightness to the bar's text (a light sky behind light text, say), or any eighth of it has a harsh bright patch, the bar gets a 50% tint of the theme background; on a dark top it stays see-through.

**x00 everywhere.** About (fastfetch), screensaver and the bar's menu button. Generated from one script, so it stays consistent, and recoloured with every theme.

**GNOME Files, without the bloat.** GNOME Files (Nautilus) replaces Omarchy's Folio, set up like Explorer: a list view with Name, Date modified, Type and Size columns (click a header to sort, newest first in one click; right-click it for more columns), folders that expand in place, full dates, tabs (`Ctrl+T`), type-to-filter and search (`Ctrl+F`), the path bar, thumbnails for images and videos, compress/extract, "Delete permanently". The bloat is gone: its file indexer (localsearch) never runs, so search is a plain, instant filename search, and full-text search is off. It is also every app's Save/Open dialog (Chromium, Claude, VS Code, GTK apps): the same view, floating at 1100×700. Files and every GTK4 window take the theme's colours on each theme change. `Super+E` opens it, as on Windows.

**The apps are already open.** Once the desktop is on screen, logging in opens Claude on workspace 1, Chromium on 2, WhatsApp Web on 3 and Spotify on 5, without switching workspaces.

**Updates can't take the desktop down.** If Hyprland reloads while an update is replacing its files, it keeps working with a few basic shortcuts and repairs itself. Wallpaper changes wait until the update is done, and the updater repairs a run that was cut off.

**The boot says x00, always.** The disk-unlock splash and login screen show the x00 logo in the theme's accent instead of "omarchy", and the Limine menu is named x00 in the theme's colours. Updates that rebuild the boot images or restore Omarchy's logo can't undo it: a pacman hook puts it back after every update (no password), the shutdown service checks again, and so does the update window.

**Lean.** No always-on animations: the shell idles at ~0% CPU. Preinstalled apps, web apps and their shortcuts removed (the list is [`packages.remove`](packages.remove)).

<br>

## ✦ One keypress, whole theme

`Super+Shift+W` → a random pick from wallhaven's 1-month top list → Aether extracts a palette → the whole desktop recolours: bar, borders, terminal, the x00 mark, panels, VS Code. Omarchy recolours the boot splash and login screen to match.

<table>
  <tr>
    <td><img src="assets/screenshots/aether/minimal.jpg" alt="minimal"></td>
    <td><img src="assets/screenshots/aether/nature.jpg" alt="nature"></td>
    <td><img src="assets/screenshots/aether/city-night.jpg" alt="city night"></td>
  </tr>
  <tr>
    <td align="center"><sub><code>x00-wall sfw minimal</code></sub></td>
    <td align="center"><sub><code>x00-wall sfw nature</code></sub></td>
    <td align="center"><sub><code>x00-wall sfw "city night"</code></sub></td>
  </tr>
</table>

<sub>Wallpapers from wallhaven: <code>lmymd2</code>, <code>x15xdo</code>, <code>gj2mxd</code>. The NSFW key works the same way; no examples here, for obvious reasons.</sub>

Any theme you make or pick (Aether, `omarchy theme set`, the theme menu) reaches everything: Omarchy recolours its apps, the x00 plugins read the live theme colours, fastfetch colours the x00 mark from the terminal palette, and Omarchy itself recolours the boot splash, login screen and shutdown icon on every theme change, no password needed. The Limine boot menu (named x00) takes the theme's colours at every shutdown and reboot.

<br>

## ✦ Keybindings

Only the changes from stock Omarchy. `Super+K` shows the full list.

| Keys | Action |
| --- | --- |
| `Super + E` / `Super + Shift + F` | Files (GNOME Files) |
| `Super + W` | Chromium (focus or launch) |
| `Super + C` | Claude (focus or launch) |
| `Super + L` | Lock |
| `Super + Tab` | Last window |
| `Super + Shift + Q` | Kill window |
| `Super + Shift + A / D` | Flip / swap the split |
| `Super + Alt + L` | Cycle workspace layout |
| `Super + Shift + W` | Random wallpaper + theme (SFW) |
| `Super + Shift + Alt + W` | Random wallpaper + theme (sketchy/NSFW) |
| `Super + Alt + W` | Wallhaven app |
| `F17` | Spotify panel (twice: the app) |
| Touchpad | Natural scrolling · bottom-right corner (or two-finger tap) right-clicks |

Off: shortcuts for the preinstalled apps that aren't installed (Omacalc, Signal, Omawrite, 1Password, tmux, herdr) and the preinstalled web apps.

<br>

## ✦ Install

Needs a working **Omarchy 4.6+** install.

```bash
git clone https://github.com/xwedx00/dotfiles ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run   # see what goes where
./install.sh
```

The installer copies every file in [`MANIFEST`](MANIFEST) into place and backs up anything it replaces. It installs [`packages.add`](packages.add) (GNOME Files, Aether, Spotify, VS Code, Obsidian, bottom, HopToDesk…) and drops [`packages.remove`](packages.remove) (Folio, Neovim, LibreOffice…), removes the preinstalled web apps, sets VS Code as the editor and GNOME Files as the file manager and Save/Open dialog, applies the toggles (opaque windows, rounded corners, no screensaver), the font sizes and the git identity, enables the plugins and the timers, and offers the wallhaven key. Then it offers the root pieces (`system/install-system.sh`): the x00 boot splash logo and boot menu, kept after updates. Log out and back in once afterwards.

Some bits are tuned to this laptop (HP EliteBook 830 G7): the `F17` key, display scale 1.25, and Smooth mode's Intel-specific notes. Adjust `config/hypr/` to taste.

<br>

## ✦ Layout

```
dotfiles/
├── MANIFEST              repo path → live path, for both scripts
├── install.sh            copy into $HOME (with backups)
├── capture.sh            copy the live system back in (scrubs personal data)
├── AGENTS.md             guide for AI agents working on this setup
├── bin/                  x00-* helper scripts (→ ~/.local/bin)
├── packages.add          packages installed on top of Omarchy
├── packages.remove       Omarchy packages taken out
├── system/               root pieces: x00 splash logo + Limine menu, pacman hook, shutdown service
├── config/
│   ├── hypr/             Hyprland overrides (Lua)
│   ├── omarchy/          shell.json, menu tweaks, branding, plugins/
│   │   └── plugins/      x00-spotify · x00.power · x00.tray · x00-menu-button · x00.image-picker ·
│   │                     x00.notifications · x00.notification-center · x00.wallhaven
│   │   └── hooks/        theme-set: recolour GNOME Files and GTK4 windows
│   ├── xdg-desktop-portal/ Save/Open dialogs from GNOME Files
│   ├── x00/              logo generator, idle timers
│   ├── systemd/user/     cache cleanup, battery log and bar tint units
│   ├── mise/             node and gh, bumped by x00-update-all
│   └── spotify-flags.conf
├── assets/               screenshots, banner
└── legacy/bspwm-2023/    the v1 rice: bspwm, sxhkd, pywal, picom
```

<br>

## ✦ Extending it

Change things live on the machine, then `./capture.sh`, review `git diff`, commit. [`AGENTS.md`](AGENTS.md) has the rules, the file map and the pitfalls, written so an AI agent (or you) can pick it up cold.

<br>

## ✦ Credits

[Omarchy](https://omarchy.org) · [Aether](https://github.com/omacom/aether) · [wallhaven](https://wallhaven.cc) · [Hyprland](https://hypr.land) · [Quickshell](https://quickshell.org)

<div align="center"><sub>MIT · v1 (bspwm, 2023) lives in <code>legacy/</code></sub></div>
