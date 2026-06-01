-- vimado/widgets/mpd.lua — "artist — title" now-playing textbox (mpc/playerctl).
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")

return function(max_len)
  max_len = max_len or 48
  local txt = wibox.widget{ markup = "—", font = palette.fonts.mono, widget = wibox.widget.textbox }
  local function update()
    awful.spawn.easy_async_with_shell(
      "mpc current 2>/dev/null || playerctl metadata --format '{{artist}} — {{title}}' 2>/dev/null",
      function(out)
        out = (out or ""):gsub("%s+$", "")
        if out == "" then out = "—" end
        if #out > max_len then out = out:sub(1, max_len - 1) .. "…" end
        txt:set_markup("<span foreground='"..palette.paper.."'>"..gears.string.xml_escape(out).."</span>")
      end)
  end
  update()
  gears.timer{ timeout = 5, autostart = true, callback = update }
  return txt
end
