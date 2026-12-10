-- Extra autostart processes.
-- o.launch_on_start("my-service")

-- x00: once the desktop, the apps below and the network are up, open one
-- floating terminal that offers every update and cleanup
-- (~/.local/bin/x00-update-all).
o.launch_on_start((os.getenv("HOME") or "") .. "/.local/bin/x00-update-prompt")

-- x00: at login, open Claude on workspace 1, Chromium on 2, WhatsApp Web on 3
-- and Spotify on 5 (~/.local/bin/x00-startup-apps, which waits for the
-- desktop). "silent" keeps you on the workspace you are looking at. The rules
-- hold until the script ends by creating the "done" file, so opening any of
-- these by hand later works as usual. They are set on every config load, not
-- at login: the titlebar plugin reloads the config right after login, which
-- would drop them.
do
  local signature = os.getenv("HYPRLAND_INSTANCE_SIGNATURE")
  local finished = signature and io.open((os.getenv("XDG_RUNTIME_DIR") or "") .. "/hypr/" .. signature .. "/x00-startup-done", "r")

  if finished then
    finished:close()
  else
    local rules = {}
    for class, workspace in pairs({
      ["^com\\.anthropic\\.Claude$"] = "1",
      ["^chromium$"] = "2",
      ["^chrome-(hnpfjngllnobngcgfapefoaidbinmjnm|web\\.whatsapp\\.com).*$"] = "3",
      ["^[Ss]potify$"] = "5",
    }) do
      table.insert(rules, hl.window_rule({ match = { class = class }, workspace = workspace .. " silent", focus_on_activate = false }))
    end

    -- Called by x00-startup-apps once it is done.
    function x00_startup_done()
      for _, rule in ipairs(rules) do
        rule:set_enabled(false)
      end
    end
  end

  o.exec_on_start((os.getenv("HOME") or "") .. "/.local/bin/x00-startup-apps")
end
