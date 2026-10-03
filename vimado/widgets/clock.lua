-- vimado/widgets/clock.lua — accent clock block: "tue 14:32"
local wibox = require("wibox")
local palette = require("vimado.palette")
local ink = require("vimado.ink")

-- undo (optional): list to push the ink unsubscribe onto, run when the
-- screen is removed (see wibar.setup)
return function(undo)
  local clock = wibox.widget.textclock(
    "<span foreground='"..palette.paper.."'>%a %H:%M</span>", 30)
  clock.font = palette.fonts.mono
  local bg = wibox.widget{
    { clock, left = 12, right = 14, widget = wibox.container.margin },
    bg = ink.current().color, fg = palette.paper,
    widget = wibox.container.background }
  local function paint(s) bg.bg = s.color end
  ink.subscribe(paint)
  if undo then undo[#undo + 1] = function() ink.unsubscribe(paint) end end
  return bg
end
