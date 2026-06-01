-- vimado/widgets/volume.lua — pamixer/amixer volume cell with scroll + mute.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")

return function()
  local lbl = wibox.widget{
    markup = "<span foreground='"..palette.ink_4.."'>vol</span>",
    font = palette.fonts.mono_sm, widget = wibox.widget.textbox }
  local val = wibox.widget{ markup = "--", font = palette.fonts.mono, widget = wibox.widget.textbox }
  local w = wibox.widget{
    { { lbl, val, spacing = 4, layout = wibox.layout.fixed.horizontal },
      left = 6, right = 6, widget = wibox.container.margin },
    widget = wibox.container.background }

  local function update()
    awful.spawn.easy_async_with_shell(
      "pamixer --get-volume 2>/dev/null || (amixer get Master | grep -o '[0-9]*%' | head -1 | tr -d %)",
      function(out)
        local v = out and out:match("%d+")
        val.markup = v and ("<span foreground='"..palette.paper.."'>"..v.."%</span>") or "--"
      end)
  end

  w:buttons(gears.table.join(
    awful.button({}, 4, function() awful.spawn("pamixer -i 5"); update() end),
    awful.button({}, 5, function() awful.spawn("pamixer -d 5"); update() end),
    awful.button({}, 1, function() awful.spawn("pamixer -t"); update() end)))

  update()
  gears.timer{ timeout = 3, autostart = true, callback = update }
  return w
end
