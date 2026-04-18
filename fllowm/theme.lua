-- fllowm/theme.lua
--
-- Nahui OS design tokens — beautiful.* theme variables.
-- Usage in rc.lua:
--
--   local beautiful = require("beautiful")
--   beautiful.init(require("fllowm.theme").dark)   -- dark (Midnight)
--   beautiful.init(require("fllowm.theme").light)  -- light (Paper)
--
-- Or merge into an existing theme:
--   local nahui = require("fllowm.theme").dark
--   for k, v in pairs(nahui) do beautiful[k] = v end

local M = {}

-- ── Midnight (dark) palette ───────────────────────────────────────────────────
local function dark()
  local surface_1   = "#141619"
  local surface_2   = "#22262B"
  local bg          = "#0E1012"

  local fg_1        = "#F2EEE6"
  local fg_2        = "#B4B0A8"
  local fg_3        = "#7A7870"
  local fg_4        = "#4B4A46"

  local accent      = "#F5A524"
  local accent_fg   = "#0E1012"
  local danger      = "#E26D6D"
  local violet      = "#B488E8"

  local border_subtle  = "#1C1F23"
  local border_default = "#22262B"

  local t = {}

  t.bg_normal        = surface_1
  t.bg_focus         = accent
  t.bg_urgent        = danger
  t.bg_minimize      = bg
  t.bg_systray       = surface_1

  t.fg_normal        = fg_2
  t.fg_focus         = fg_1
  t.fg_urgent        = fg_1
  t.fg_minimize      = fg_4

  t.wibar_height     = 24
  t.wibar_bg         = surface_1
  t.wibar_fg         = fg_1
  t.wibar_border_color = border_subtle
  t.wibar_border_width = 0

  t.border_width     = 2
  t.border_normal    = border_default
  t.border_focus     = accent
  t.border_urgent    = danger
  t.border_marked    = violet

  t.useless_gap      = 8

  t.taglist_bg_focus    = accent
  t.taglist_fg_focus    = accent_fg
  t.taglist_bg_occupied = surface_1
  t.taglist_fg_occupied = fg_2
  t.taglist_bg_empty    = surface_1
  t.taglist_fg_empty    = fg_4
  t.taglist_bg_urgent   = surface_1
  t.taglist_fg_urgent   = danger

  t.tasklist_bg_normal    = surface_1
  t.tasklist_fg_normal    = fg_2
  t.tasklist_bg_focus     = surface_2
  t.tasklist_fg_focus     = fg_1
  t.tasklist_bg_minimize  = surface_1
  t.tasklist_fg_minimize  = fg_4
  t.tasklist_bg_urgent    = surface_1
  t.tasklist_fg_urgent    = danger

  t.titlebar_height       = 20
  t.titlebar_bg_normal    = surface_1
  t.titlebar_fg_normal    = fg_3
  t.titlebar_bg_focus     = surface_2
  t.titlebar_fg_focus     = fg_1

  t.menu_height     = 24
  t.menu_width      = 200
  t.menu_bg_normal  = surface_1
  t.menu_bg_focus   = surface_2
  t.menu_fg_normal  = fg_2
  t.menu_fg_focus   = fg_1
  t.menu_border_color = border_default
  t.menu_border_width = 1

  t.notification_bg          = surface_1
  t.notification_fg          = fg_1
  t.notification_border_color = accent
  t.notification_border_width = 2
  t.notification_font        = "JetBrains Mono 10"
  t.notification_margin      = 10
  t.notification_width       = 300
  t.notification_max_height  = 200
  t.notification_position    = "top_right"

  t.font             = "Inter Tight 10"

  t.hotkeys_bg             = surface_1
  t.hotkeys_fg             = fg_1
  t.hotkeys_border_width   = 1
  t.hotkeys_border_color   = border_default
  t.hotkeys_group_margin   = 24
  t.hotkeys_font           = "Inter Tight 11"
  t.hotkeys_description_font = "JetBrains Mono 9"

  t.wallpaper        = nil

  return t
end

-- ── Paper (light) palette ─────────────────────────────────────────────────────
local function light()
  local surface_1   = "#FFFFFF"
  local surface_2   = "#F7F4EE"
  local wibar_bg    = "#F3F0EA"

  local fg_1        = "#1A1815"
  local fg_2        = "#54524C"
  local fg_3        = "#84827B"
  local fg_4        = "#B5B3AC"

  local accent      = "#B87516"
  local accent_fg   = "#FFFFFF"
  local danger      = "#B84B4B"
  local violet      = "#7A52B8"

  local border_subtle  = "#E8E4DC"
  local border_default = "#DDD8CE"

  local t = {}

  t.bg_normal        = surface_1
  t.bg_focus         = accent
  t.bg_urgent        = danger
  t.bg_minimize      = surface_2
  t.bg_systray       = surface_1

  t.fg_normal        = fg_2
  t.fg_focus         = fg_1
  t.fg_urgent        = fg_1
  t.fg_minimize      = fg_4

  t.wibar_height     = 24
  t.wibar_bg         = wibar_bg
  t.wibar_fg         = fg_1
  t.wibar_border_color = border_subtle
  t.wibar_border_width = 0

  t.border_width     = 2
  t.border_normal    = border_default
  t.border_focus     = accent
  t.border_urgent    = danger
  t.border_marked    = violet

  t.useless_gap      = 8

  t.taglist_bg_focus    = accent
  t.taglist_fg_focus    = accent_fg
  t.taglist_bg_occupied = surface_1
  t.taglist_fg_occupied = fg_2
  t.taglist_bg_empty    = surface_1
  t.taglist_fg_empty    = fg_4
  t.taglist_bg_urgent   = surface_1
  t.taglist_fg_urgent   = danger

  t.tasklist_bg_normal    = surface_1
  t.tasklist_fg_normal    = fg_2
  t.tasklist_bg_focus     = surface_2
  t.tasklist_fg_focus     = fg_1
  t.tasklist_bg_minimize  = surface_1
  t.tasklist_fg_minimize  = fg_4
  t.tasklist_bg_urgent    = surface_1
  t.tasklist_fg_urgent    = danger

  t.titlebar_height       = 20
  t.titlebar_bg_normal    = surface_1
  t.titlebar_fg_normal    = fg_3
  t.titlebar_bg_focus     = surface_2
  t.titlebar_fg_focus     = fg_1

  t.menu_height     = 24
  t.menu_width      = 200
  t.menu_bg_normal  = surface_1
  t.menu_bg_focus   = surface_2
  t.menu_fg_normal  = fg_2
  t.menu_fg_focus   = fg_1
  t.menu_border_color = border_default
  t.menu_border_width = 1

  t.notification_bg          = surface_1
  t.notification_fg          = fg_1
  t.notification_border_color = accent
  t.notification_border_width = 2
  t.notification_font        = "JetBrains Mono 10"
  t.notification_margin      = 10
  t.notification_width       = 300
  t.notification_max_height  = 200
  t.notification_position    = "top_right"

  t.font             = "Inter Tight 10"

  t.hotkeys_bg             = surface_1
  t.hotkeys_fg             = fg_1
  t.hotkeys_border_width   = 1
  t.hotkeys_border_color   = border_default
  t.hotkeys_group_margin   = 24
  t.hotkeys_font           = "Inter Tight 11"
  t.hotkeys_description_font = "JetBrains Mono 9"

  t.wallpaper        = nil

  return t
end

M.dark  = dark()
M.light = light()

return M
