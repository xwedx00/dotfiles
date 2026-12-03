-- Extra autostart processes.
-- o.launch_on_start("my-service")

-- x00: once the network is up after login, open one floating terminal that
-- offers every update and cleanup (~/.local/bin/x00-update-all).
o.launch_on_start((os.getenv("HOME") or "") .. "/.local/bin/x00-update-prompt")
