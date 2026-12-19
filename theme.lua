-- theme.lua — vimado beautiful theme. beautiful.init(".../theme.lua") gives a
-- styled engine; the wibar/sidebar/decor/launcher modules are layered on by rc.lua.
local palette = require("vimado.palette")
-- the active theme's role tokens (vimado/tokens.lua), named as in the spec
local role = palette.role

local theme = {}
theme.dir = require("vimado.config").root

theme.font       = palette.fonts.ui
theme.font_title = palette.fonts.title

theme.bg_normal   = palette.paper
theme.bg_focus    = role.row_active_bg
theme.bg_urgent   = role.danger
theme.bg_minimize = palette.paper_edge
theme.bg_systray  = role.wibar_bg

theme.fg_normal   = palette.ink
theme.fg_focus    = role.row_active_fg
theme.fg_urgent   = palette.paper
theme.fg_minimize = role.task_fg_minimized

theme.useless_gap       = palette.metrics.useless_gap
theme.gap_single_client = true
theme.border_width  = palette.metrics.border_width
theme.border_normal = role.client_border_normal
theme.border_focus  = role.client_border_focus
theme.border_marked = role.client_border_marked
-- awesome's development branch names them border_color_* (the old ones are deprecated there)
theme.border_color_normal = theme.border_normal
theme.border_color_active = theme.border_focus
theme.border_color_marked = theme.border_marked
theme.border_color_new    = theme.border_normal
theme.border_urgent = role.client_border_urgent
theme.border_color_urgent = theme.border_urgent
theme.border_frozen = role.client_border_frozen  -- SIGSTOPped client (#169)
theme.border_agent  = role.agent  -- 800ms after an MCP agent touched a window (#93)

theme.taglist_bg_focus    = role.tag_bg_focus
theme.taglist_fg_focus    = role.tag_fg_focus
theme.taglist_bg_occupied = palette.ink_2
theme.taglist_fg_occupied = role.tag_fg_occupied
theme.taglist_bg_empty    = role.wibar_bg
theme.taglist_fg_empty    = role.tag_fg_empty

theme.tasklist_bg_normal = role.wibar_bg
theme.tasklist_fg_normal = role.task_fg_normal
theme.tasklist_bg_focus  = role.task_bg_focus
theme.tasklist_fg_focus  = role.task_fg_focus

theme.titlebar_bg_normal = role.titlebar_bg
theme.titlebar_fg_normal = role.titlebar_fg
theme.titlebar_bg_focus  = role.titlebar_bg_focus
theme.titlebar_fg_focus  = role.titlebar_fg_focus

theme.menu_height       = palette.px(22)
theme.menu_width        = 220
theme.menu_bg_normal    = palette.paper
theme.menu_fg_normal    = palette.ink
theme.menu_bg_focus     = role.menu_active_bg
theme.menu_fg_focus     = role.menu_active_fg
theme.menu_border_width = palette.metrics.border_width
theme.menu_border_color = palette.ink

theme.notification_bg           = palette.paper
theme.notification_fg           = palette.ink
theme.notification_border_color = palette.ink
theme.notification_border_width = 2
theme.notification_margin       = 12
theme.notification_font         = palette.fonts.ui

-- vimado AI paints in `ai` (manga: magenta ink; nahui: violet), never the accent.
-- Read by vimado/ai via beautiful.ai. Manga holds the thinking pulse still.
theme.ai = {
  fg = role.ai, hover = role.ai_hover, press = role.ai_press,
  soft = role.ai_soft, surface = role.ai_surface,
  border = role.ai_border, border_glow = role.ai_border_glow,
  on_ai = role.ai_fg, ready = role.ai_ready, ready_soft = role.ai_ready_soft,
  thinking = role.ai_thinking, thinking_soft = role.ai_thinking_soft,
  error = role.ai_error,
  wibar_fg = role.wibar_fg,
  wibar_dot = role.wibar_ai_dot, wibar_pulse = role.wibar_ai_pulse,
  animate = palette.skin == "nahui",
  -- the chat's card (components/AIChat): surface-2 window, a surface-3 head (manga:
  -- an ink head), hairline rules, the user's avatar in accent (the card's one
  -- accent, never a frame or caret), square chips in manga
  window = role.surface_2, rule = role.border_subtle, fg2 = role.fg_2, fg3 = role.fg_3,
  head_bg = palette.skin == "nahui" and role.surface_3 or role.fg_1,
  head_fg = palette.skin == "nahui" and role.fg_1 or role.bg,
  user_bg = palette.skin == "nahui" and role.accent_soft or role.accent,
  user_fg = palette.skin == "nahui" and role.accent or role.bg,
  chip_round = palette.skin == "nahui",
  tag_colors = { role.tag_color_1, role.tag_color_2, role.tag_color_3,
                 role.tag_color_4, role.tag_color_5, role.tag_color_6 },
}

theme.wallpaper = nil  -- drawn by vimado/wallpaper.lua

return theme
