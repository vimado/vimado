-- vimado/widgets/clock.lua — accent clock block: "tue 14:32"
local wibox = require("wibox")
local palette = require("vimado.palette")
local ink = require("vimado.ink")

return function()
  local clock = wibox.widget.textclock(
    "<span foreground='"..palette.paper.."'>%a %H:%M</span>", 30)
  clock.font = palette.fonts.mono
  local bg = wibox.widget{
    { clock, left = 12, right = 14, widget = wibox.container.margin },
    bg = ink.current().color, fg = palette.paper,
    widget = wibox.container.background }
  ink.subscribe(function(s) bg.bg = s.color end)
  return bg
end
