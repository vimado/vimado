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

  -- same pamixer -> amixer fallback as the reader, and re-read only once the
  -- change has landed (a plain spawn races the read and shows the old value)
  local function change(pamixer_args, amixer_args)
    awful.spawn.easy_async_with_shell(
      "pamixer " .. pamixer_args .. " 2>/dev/null || amixer -q set Master " .. amixer_args,
      function() update() end)
  end
  w:buttons(gears.table.join(
    awful.button({}, 4, function() change("-i 5", "5%+") end),
    awful.button({}, 5, function() change("-d 5", "5%-") end),
    awful.button({}, 1, function() change("-t", "toggle") end)))

  update()
  return w, gears.timer{ timeout = 3, autostart = true, callback = update }
end
