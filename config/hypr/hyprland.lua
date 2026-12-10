-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/


-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy: its bootstrap (path setup), then its defaults.
--
-- x00: an update replaces these files, and a reload at that moment (changing
-- the wallpaper does one) finds them missing. Left alone, Hyprland then goes
-- into emergency mode, where Super+M quits the session and kills the update.
-- So keep a few safe binds instead, and x00-hypr-recover reloads once the
-- files are back.
local loaded, problem = pcall(function()
  dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")
  require("default.hypr.omarchy")
end)

if not loaded then
  hl.bind("SUPER + RETURN", hl.dsp.exec_cmd("xdg-terminal-exec"))
  hl.bind("SUPER + Q", hl.dsp.window.close())
  for i = 1, 9 do
    hl.bind("SUPER + " .. i, hl.dsp.focus({ workspace = tostring(i) }))
  end
  hl.exec_cmd((os.getenv("HOME") or "") .. "/.local/bin/x00-hypr-recover")
  error("Omarchy's files are being updated. Nothing to do: this fixes itself. (" .. tostring(problem) .. ")")
end

-- x00: Chromium always opens on workspace 2. Before hypr.autostart, whose login
-- rule (same workspace, without switching to it) has to win.
o.window("^(chromium)$", { workspace = "2" })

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

-- x00: smoother frames on this laptop's Intel UHD (Comet Lake GT2) iGPU.
hl.config({
  render = {
    new_render_scheduling = true,
  },
})

-- x00: Smooth mode (x00-smooth-mode, battery panel): while it is on, drop the
-- glass blur. Placed after the toggles above so it wins over Glassy windows.
do
  local state = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/x00/smooth-mode"
  local f = io.open(state, "r")
  if f then
    f:close()
    hl.config({ decoration = { blur = { enabled = false } } })
  end
end
