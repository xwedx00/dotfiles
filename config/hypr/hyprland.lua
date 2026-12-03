-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Add any other personal Hyprland configuration below.
-- o.window("qemu", { workspace = "5" })

-- Zen always opens on workspace 2, like the old bspwm rule for Firefox.
o.window("^(zen)$", { workspace = "2" })

-- Smoother frames on this laptop's Intel UHD (Comet Lake GT2) iGPU: Hyprland's
-- render scheduling "should improve FPS on underpowered devices".
hl.config({
  render = {
    new_render_scheduling = true,
  },
})

-- Smooth mode (x00-smooth-mode, battery panel): while it is on, drop the glass
-- blur. Placed after the toggles above so it wins over Glassy windows.
do
  local state = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/x00/smooth-mode"
  local f = io.open(state, "r")
  if f then
    f:close()
    hl.config({ decoration = { blur = { enabled = false } } })
  end
end
