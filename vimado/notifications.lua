-- vimado/notifications.lua — manga-styled naughty notifications (AwesomeWM 4.3).
local naughty = require("naughty")
local beautiful = require("beautiful")
local palette = require("vimado.palette")

local N = {}

function N.setup()
  naughty.config.padding = 14
  naughty.config.spacing = 8
  naughty.config.defaults.timeout      = 6
  naughty.config.defaults.margin       = 12
  naughty.config.defaults.border_width = 2
  naughty.config.defaults.position     = "top_right"
  naughty.config.defaults.font         = palette.fonts.mono

  beautiful.notification_bg           = palette.paper
  beautiful.notification_fg           = palette.ink
  beautiful.notification_border_color = palette.ink
  beautiful.notification_border_width = 2
  beautiful.notification_font         = palette.fonts.mono

  naughty.config.presets.normal.bg           = palette.paper
  naughty.config.presets.normal.fg           = palette.ink
  naughty.config.presets.normal.border_color = palette.ink

  naughty.config.presets.critical.bg           = palette.ansi.red
  naughty.config.presets.critical.fg           = palette.paper
  naughty.config.presets.critical.border_color = palette.ink

  naughty.config.presets.low.bg           = palette.paper_2
  naughty.config.presets.low.fg           = palette.ink_3
  naughty.config.presets.low.border_color = palette.ink_4
end

return N
