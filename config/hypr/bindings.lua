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

-- Spotify (x00.spotify shell plugin) on the F17 key (xkb keycode 195), sent
-- straight to the shell as a global shortcut, so a press spawns nothing.
-- One press: toggle the panel (starts Spotify on workspace 5, or the next
-- empty one, if it isn't running). Two quick presses: open the Spotify app.
-- Inside the panel: Left/Right previous/next, Up repeat, Down shuffle,
-- Space play/pause, Esc close.
o.bind("code:195", "Spotify panel (twice: open Spotify)", hl.dsp.global("x00spotify:key"))

-- ---------------------------------------------------------------------------
-- x00 shortcut review (2026-12-03)
-- ---------------------------------------------------------------------------

-- Shortcuts for preinstalled apps that have been removed. Omarchy already
-- switches these off (~/.local/state/omarchy/preinstalls-removed); unbinding
-- them here keeps them off even if that marker goes away. Runs first, so the
-- bindings below can reuse any of these keys.
for _, keys in ipairs({
  "SUPER + SHIFT + Q", "XF86Calculator", "SUPER + SHIFT + ALT + M", -- Calculator, Music TUI
  "SUPER + SHIFT + G", "SUPER + SHIFT + O", "SUPER + SHIFT + W",     -- Signal, Obsidian, Omawrite
  "SUPER + SHIFT + SLASH",                                           -- 1Password
  "SUPER + SHIFT + A", "SUPER + SHIFT + ALT + A",                    -- ChatGPT, Grok
  "SUPER + SHIFT + C", "SUPER + SHIFT + E", "SUPER + SHIFT + ALT + E", -- HEY calendar/email
  "SUPER + SHIFT + Y", "SUPER + SHIFT + ALT + G", "SUPER + SHIFT + CTRL + G", -- YouTube, WhatsApp, Messages
  "SUPER + SHIFT + P", "SUPER + SHIFT + S",                          -- Google Photos, Maps
  "SUPER + SHIFT + X", "SUPER + SHIFT + ALT + X",                    -- X, X Post
  -- tmux and herdr were uninstalled (2026-12-03):
  "SUPER + ALT + RETURN", "SUPER + CTRL + RETURN",                   -- Tmux, Herdr
  "SUPER + ALT + K", "SUPER + CTRL + K",                             -- Tmux / Herdr keybindings
  "CTRL + SPACE",                                                    -- tmux/Herdr prefix pass-through
}) do
  hl.unbind(keys)
end

-- Super+E: file manager (Nautilus), a new window each press.
o.bind("SUPER + E", "File manager", { omarchy = "nautilus" })

-- Super+W: Zen, bringing an open Zen window forward or starting it.
-- Was "Close window"; Super+Q still closes windows.
o.rebind("SUPER + W", "Browser (Zen)", { launch = "zen-browser", focus = "zen" })

-- Super+C: Claude desktop, bringing its window forward or starting it.
-- Was "Universal copy"; Ctrl+C copies (Ctrl+Shift+C in terminals), and
-- Super+V / Super+X still paste and cut.
o.rebind("SUPER + C", "Claude", { launch = "claude-desktop", focus = "com.anthropic.Claude" })

-- From the old bspwm setup (dotfiles: sxhkd/sxhkdrc) ------------------------

-- Super+Shift+Q: force-kill the focused window (Super+Q is the normal close).
o.bind("SUPER + SHIFT + Q", "Kill window", hl.dsp.window.kill())

-- Super+Shift+A / D: the nearest Hyprland has to bspwm's rotate. A flips the
-- split between side-by-side and stacked (same as Super+J); D swaps the two
-- sides of the split.
o.bind("SUPER + SHIFT + A", "Rotate split", hl.dsp.layout("togglesplit"))
o.bind("SUPER + SHIFT + D", "Swap split sides", hl.dsp.layout("swapsplit"))

-- Super+L: lock (Super+Ctrl+L still locks too). Cycling the workspace layout
-- moves from Super+L to Super+Alt+L, which was "cycle layout back".
o.rebind("SUPER + L", "Lock system", "omarchy-system-lock")
o.rebind("SUPER + ALT + L", "Cycle workspace layout", "omarchy-hyprland-workspace-layout-toggle")

-- Super+Tab: back to the previously focused window (was "next workspace";
-- Super+Shift+Tab, Super+1-0 and Super+scroll still move between workspaces).
o.rebind("SUPER + TAB", "Focus last window", (os.getenv("HOME") or "") .. "/.local/bin/x00-focus-last")

-- Wallpaper + matching theme (x00-wall: wallhaven → Aether → omarchy theme set).
-- Replaces the old pywal setup. Super+Ctrl+W (Omarchy's background switcher)
-- still picks from the current theme's own backgrounds.
local x00_wall = (os.getenv("HOME") or "") .. "/.local/bin/x00-wall"
o.bind("SUPER + SHIFT + W", "Random wallpaper + theme (SFW)", x00_wall .. " sfw")
o.bind("SUPER + SHIFT + ALT + W", "Random wallpaper + theme (NSFW)", x00_wall .. " nsfw")
