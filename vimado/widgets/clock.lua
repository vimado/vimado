-- vimado/widgets/clock.lua — accent clock block (.wibar-clock): an ink "TUE"
-- chip in 9px tracked caps, then the 12px date and time
-- (wibar.clock_format, upper-cased like the chip).
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local ui = require("vimado.ui")
local config = require("vimado.config")

-- undo (optional): list to push the ink unsubscribe and the timer stop onto,
-- run when the screen is removed (see wibar.setup)
return function(undo)
  local day = wibox.widget{ font = palette.fonts.mono_2xs, widget = wibox.widget.textbox }
  local time = wibox.widget{ font = palette.fonts.mono, widget = wibox.widget.textbox }
  -- the timer wakes every 15s, the text changes once a minute: set_caps
  -- (markup + a size measure) only for a changed string (#526)
  local last_day, last_time
  local function tick()
    local d, t = os.date("%a"):upper(), gears.string.xml_escape(os.date(config.wibar.clock_format):upper())
    if d ~= last_day then
      last_day = d
      ui.set_caps(day, "<span foreground='" .. palette.paper .. "'>" .. d .. "</span>", 1650)
    end
    if t ~= last_time then
      last_time = t
      ui.set_caps(time, "<span foreground='" .. palette.paper .. "'>" .. t .. "</span>", 550)
    end
  end
  local timer = gears.timer{ timeout = 15, autostart = true, call_now = true, callback = tick }
  local chip = wibox.widget{
    { { day, left = palette.dpx(6), right = palette.dpx(6), top = palette.dpx(2), bottom = palette.dpx(2), widget = wibox.container.margin },
      bg = palette.ink, widget = wibox.container.background },
    valign = "center", widget = wibox.container.place }
  local bg = wibox.widget{
    { { chip, time, spacing = palette.dpx(8), layout = wibox.layout.fixed.horizontal },
      left = palette.dpx(14), right = palette.dpx(14), widget = wibox.container.margin },
    bg = ink.current().color, fg = palette.paper,
    widget = wibox.container.background }
  local function paint(s) bg.bg = s.color end
  ink.subscribe(paint)
  if undo then
    undo[#undo + 1] = function() ink.unsubscribe(paint) end
    undo[#undo + 1] = function() timer:stop() end
  end
  return bg
end
