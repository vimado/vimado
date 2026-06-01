-- theme.lua — vimado beautiful theme. beautiful.init(".../theme.lua") gives a
-- styled engine; the wibar/taskbar/decor/launcher modules are layered on by rc.lua.
local gears = require("gears")
local palette = require("vimado.palette")
local ink = require("vimado.ink")

local theme = {}
theme.dir = gears.filesystem.get_configuration_dir()

theme.font       = palette.fonts.mono
theme.font_title = palette.fonts.title

theme.bg_normal   = palette.paper
theme.bg_focus    = palette.ink
theme.bg_urgent   = palette.ansi.red
theme.bg_minimize = palette.paper_edge
theme.bg_systray  = palette.ink

theme.fg_normal   = palette.ink
theme.fg_focus    = palette.paper
theme.fg_urgent   = palette.paper
theme.fg_minimize = palette.ink_3

theme.useless_gap       = palette.metrics.useless_gap
theme.gap_single_client = true
theme.border_width  = palette.metrics.border_width
theme.border_normal = palette.ink_4
theme.border_focus  = ink.current().color   -- updated by rc.lua on ink change
theme.border_marked = palette.ansi.red

theme.taglist_bg_focus    = palette.paper
theme.taglist_fg_focus    = palette.ink
theme.taglist_bg_occupied = palette.ink_2
theme.taglist_fg_occupied = palette.paper
theme.taglist_bg_empty    = palette.ink
theme.taglist_fg_empty    = palette.ink_4

theme.tasklist_bg_normal = palette.ink
theme.tasklist_fg_normal = palette.ink_4
theme.tasklist_bg_focus  = palette.ink_2
theme.tasklist_fg_focus  = palette.paper

theme.titlebar_bg_normal = palette.ink_3
theme.titlebar_fg_normal = palette.paper
theme.titlebar_bg_focus  = palette.ink
theme.titlebar_fg_focus  = palette.paper

theme.menu_height       = 22
theme.menu_width        = 220
theme.menu_bg_normal    = palette.paper
theme.menu_fg_normal    = palette.ink
theme.menu_bg_focus     = palette.ink
theme.menu_fg_focus     = palette.paper
theme.menu_border_width = palette.metrics.border_width
theme.menu_border_color = palette.ink

theme.notification_bg           = palette.paper
theme.notification_fg           = palette.ink
theme.notification_border_color = palette.ink
theme.notification_border_width = 2
theme.notification_margin       = 12
theme.notification_font         = palette.fonts.mono

theme.wallpaper = nil  -- drawn by vimado/wallpaper.lua

return theme
