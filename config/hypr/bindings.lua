-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

-- ---------------------------------------------------------------------------
-- x00 (ported to Omarchy 4.6 on 2026-12-06)
-- ---------------------------------------------------------------------------

-- Spotify (x00.spotify shell plugin) on F17 (xkb keycode 195), sent straight
-- to the shell. One press: toggle the panel (starts Spotify on workspace 5, or
-- the next empty one). Two quick presses: open the Spotify app.
o.bind("code:195", "Spotify panel (twice: open Spotify)", hl.dsp.global("x00spotify:key"))

-- Shortcuts for removed preinstalled apps stay off even if the
-- preinstalls-removed marker goes away. Runs first so keys can be reused below.
for _, keys in ipairs({
  "SUPER + SHIFT + Q", "XF86Calculator", "SUPER + SHIFT + ALT + M",
  "SUPER + SHIFT + G", "SUPER + SHIFT + W",
  "SUPER + SHIFT + SLASH",
  "SUPER + SHIFT + A", "SUPER + SHIFT + ALT + A",
  "SUPER + SHIFT + C", "SUPER + SHIFT + E", "SUPER + SHIFT + ALT + E",
  "SUPER + SHIFT + Y", "SUPER + SHIFT + ALT + G", "SUPER + SHIFT + CTRL + G",
  "SUPER + SHIFT + P", "SUPER + SHIFT + S",
  "SUPER + SHIFT + X", "SUPER + SHIFT + ALT + X",
  "SUPER + ALT + RETURN", "SUPER + CTRL + RETURN",
  "SUPER + ALT + K", "SUPER + CTRL + K",
  "CTRL + SPACE",
}) do
  hl.unbind(keys)
end

-- File manager: GNOME Files (Nautilus, list view like Explorer), instead
-- of Omarchy's Folio. Super+E as on Windows. Each press opens a new window.
o.bind("SUPER + E", "File manager", "uwsm-app -- nautilus --new-window")
o.rebind("SUPER + SHIFT + F", "File manager", "uwsm-app -- nautilus --new-window")
o.rebind("SUPER + ALT + SHIFT + F", "File manager (cwd)", "sh -c 'exec uwsm-app -- nautilus --new-window \"$(omarchy-cmd-terminal-cwd)\"'")

-- Super+W: Chromium, bringing an open window forward or starting it.
-- Was "Close window"; Super+Q still closes windows.
o.rebind("SUPER + W", "Browser (Chromium)", { launch = "chromium", focus = "^chromium$" })

-- Super+C: Claude desktop. Was "Universal copy"; Ctrl+C still copies.
o.rebind("SUPER + C", "Claude", { launch = "claude-desktop", focus = "com.anthropic.Claude" })

-- Super+Shift+T: bottom (btm), the system monitor. Omarchy opens btop here,
-- which x00 replaced.
o.rebind("SUPER + SHIFT + T", "Activity (bottom)", { tui = "btm" })

-- Super+Shift+O: Obsidian notes (Omarchy's own shortcut, kept off while its
-- preinstalled apps count as removed).
o.rebind("SUPER + SHIFT + O", "Obsidian", { launch = "obsidian", focus = "^md.obsidian.Obsidian$" })

-- Super+Shift+Q: force-kill the focused window.
o.bind("SUPER + SHIFT + Q", "Kill window", hl.dsp.window.kill())

-- Super+Shift+A / D: flip the split / swap its two sides (bspwm-style rotate).
o.bind("SUPER + SHIFT + A", "Rotate split", hl.dsp.layout("togglesplit"))
o.bind("SUPER + SHIFT + D", "Swap split sides", hl.dsp.layout("swapsplit"))

-- Super+L: lock. Cycling the workspace layout moves to Super+Alt+L.
o.rebind("SUPER + L", "Lock system", "omarchy-system-lock")
o.rebind("SUPER + ALT + L", "Cycle workspace layout", "omarchy-hyprland-workspace-layout-toggle")

-- Super+Tab: back to the previously focused window.
o.rebind("SUPER + TAB", "Focus last window", (os.getenv("HOME") or "") .. "/.local/bin/x00-focus-last")

-- Wallpaper + matching theme (x00-wall: wallhaven -> Aether -> omarchy theme set).
local x00_wall = (os.getenv("HOME") or "") .. "/.local/bin/x00-wall"
o.bind("SUPER + SHIFT + W", "Random wallpaper + theme (SFW)", x00_wall .. " sfw")
o.bind("SUPER + SHIFT + ALT + W", "Random wallpaper + theme (NSFW)", x00_wall .. " nsfw")
o.bind("SUPER + ALT + W", "Wallhaven app (taste, dry runs, history)", "omarchy-shell shell summon x00.wallhaven '{}'")
