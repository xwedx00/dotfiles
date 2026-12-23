-- Change the default Omarchy look'n'feel.

-- Opt another application in to Omarchy's standard transparency.
-- Find its class with: hyprctl clients
-- o.transparent_window("my-app")
-- o.transparent_window("my-app", "0.9 0.85") -- Custom active/inactive opacity.

-- x00: GNOME Files is also every app's Save/Open dialog (nautilus.portal,
-- see hyprland-portals.conf). A Files window opens titled "Loading…"; a
-- dialog opens with the title the app asked for ("Save File", "Open", …).
-- So every Files window that didn't start as "Loading…" (the dialogs, and
-- Properties) floats, centred, big enough for the list view. Omarchy already
-- lets Files show the wallpaper through (off while "opaque windows" is on).
o.window({ class = "org\\.gnome\\.Nautilus", initial_title = "negative:Loading.*" }, { tag = "-floating-window" })
o.window({ class = "org\\.gnome\\.Nautilus", initial_title = "negative:Loading.*" }, { float = true })
o.window({ class = "org\\.gnome\\.Nautilus", initial_title = "negative:Loading.*" }, { center = true })
o.window({ class = "org\\.gnome\\.Nautilus", initial_title = "negative:Loading.*" }, { size = { 1100, 700 } })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#general
-- hl.config({
--   general = {
--     -- No gaps between windows or borders.
--     gaps_in = 0,
--     gaps_out = 0,
--     border_size = 0,
--
--     -- Change to niri-like side-scrolling layout.
--     layout = "scrolling",
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#decoration
-- hl.config({
--   decoration = {
--     -- Use round window corners.
--     rounding = 8,
--
--     -- Dim unfocused windows (0.0 = no dim, 1.0 = fully dimmed).
--     dim_inactive = true,
--     dim_strength = 0.15,
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#animations
-- hl.config({
--   animations = {
--     -- Disable all animations.
--     enabled = false,
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#layout
-- hl.config({
--   layout = {
--     -- Avoid overly wide single-window layouts on wide screens.
--     single_window_aspect_ratio = { 1, 1 },
--   },
-- })

-- https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/
-- hl.config({
--   scrolling = {
--     -- See only one column per screen instead of two.
--     column_width = 0.97,
--   },
-- })

-- x00: an app asking for attention never takes focus or switches workspace;
-- only your keyboard and mouse do. Omarchy's default is true, so browsers
-- driven by agents (workspaces 5-14) kept pulling the screen to themselves.
hl.config({ misc = { focus_on_activate = false } })

-- x00: the agents' browser windows (~/Project/business/kit/tools/window.mjs)
-- open quietly on their own workspaces: desktop views on 5-8 and 11-14, phone
-- views three abreast on 9 and 10. That tool sets the same rules itself, but
-- only until the next reload (a wallpaper change is one); here they last.
o.window("^film-", { no_initial_focus = true })
for i, workspace in ipairs({ 5, 6, 7, 8, 11, 12, 13, 14 }) do
  o.window("^(film-d" .. (i - 1) .. ")$", { workspace = workspace .. " silent" })
end
for i = 0, 5 do
  o.window("^(film-p" .. i .. ")$", {
    workspace = (i < 3 and 9 or 10) .. " silent",
    float = true,
    size = "500 820",
    move = (6 + (i % 3) * 512) .. " 34",
  })
end
