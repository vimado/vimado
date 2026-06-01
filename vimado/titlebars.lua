-- vimado/titlebars.lua — ASCII manga titlebars for clients.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")

local TB = {}

local function ctl(symbol, color, action)
  local tb = wibox.widget{
    markup = "<span foreground='"..color.."'>"..symbol.."</span>",
    font = palette.fonts.mono, align = "center", valign = "center",
    widget = wibox.widget.textbox }
  local w = wibox.widget{ tb, forced_width = 24, widget = wibox.container.background }
  w:buttons(gears.table.join(awful.button({}, 1, action)))
  return w
end

function TB.setup()
  client.connect_signal("request::titlebars", function(c)
    local drag = gears.table.join(
      awful.button({}, 1, function()
        c:emit_signal("request::activate", "titlebar", { raise = true })
        awful.mouse.client.move(c)
      end),
      awful.button({}, 3, function()
        c:emit_signal("request::activate", "titlebar", { raise = true })
        awful.mouse.client.resize(c)
      end))

    local title = wibox.widget{
      markup = "<span foreground='"..palette.ansi.red.."'>◐</span> "..
               "<span foreground='"..palette.paper.."'>"..(gears.string.xml_escape((c.class or "app"):lower())).."</span>",
      font = palette.fonts.mono, widget = wibox.widget.textbox }

    awful.titlebar(c, { size = 22, bg = palette.ink, fg = palette.paper }):setup{
      { { title, left = 10, widget = wibox.container.margin },
        buttons = drag, layout = wibox.layout.fixed.horizontal },
      { buttons = drag, layout = wibox.layout.flex.horizontal },
      { ctl("–", palette.paper,    function() c.minimized = true end),
        ctl("□", palette.paper,    function() c.maximized = not c.maximized end),
        ctl("×", palette.ansi.red, function() c:kill() end),
        layout = wibox.layout.fixed.horizontal },
      layout = wibox.layout.align.horizontal }
  end)
end

return TB
