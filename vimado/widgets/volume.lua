-- vimado/widgets/volume.lua — pamixer/amixer volume cell with scroll + mute.
-- Returns widget, timer.
local awful = require("awful")
local gears = require("gears")
local palette = require("vimado.palette")
local sysmon = require("vimado.widgets.sysmon")

return function(horizontal)
  local w, val = sysmon.cell("vol", horizontal)

  local function update()
    awful.spawn.easy_async_with_shell(
      "pamixer --get-volume 2>/dev/null || (amixer get Master | grep -o '[0-9]*%' | head -1 | tr -d %)",
      function(out)
        local v = out and out:match("%d+")
        val.markup = "<span foreground='"..palette.ink.."'>"..(v or "--").."</span>"
      end)
  end

  w:buttons(gears.table.join(
    awful.button({}, 4, function() awful.spawn("pamixer -i 5"); update() end),
    awful.button({}, 5, function() awful.spawn("pamixer -d 5"); update() end),
    awful.button({}, 1, function() awful.spawn("pamixer -t"); update() end)))

  update()
  return w, gears.timer{ timeout = 3, autostart = true, callback = update }
end
