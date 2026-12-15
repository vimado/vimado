-- spec/ai/integration/rc_test_prompt.lua
-- Minimal AwesomeWM config that loads vimado AI with widget.type = "simple".
-- The prompt textbox is embedded in a wibar so awful.prompt.run can grab input.
-- Used by xvfb-run integration tests for the prompt_widget.

pcall(require, "luarocks.loader")

awful     = require("awful")     -- global: actions.lua references awful as a global
beautiful = require("beautiful") -- global: actions.lua (set_beautiful) references beautiful as a global
local wibox = require("wibox")
local gears = require("gears")

beautiful.init(gears.filesystem.get_themes_dir() .. "default/theme.lua")

-- Basic screen setup
awful.layout.layouts = { awful.layout.suit.tile }
screen.connect_signal("request::desktop_decoration", function(s)
  awful.tag({ "1" }, s, awful.layout.layouts[1])
end)

-- Load vimado AI with simple widget type, pointing at mock Ollama on port 19999
require("vimado.compat").unix_streams() -- vimado.setup does this; here vimado.ai runs alone
local vimado_ai = require("vimado.ai")
local fl = vimado_ai.setup({
  widget     = { type = "simple" },
  ollama = {
    host  = "127.0.0.1",
    port  = 19999,
    model = "mock",
  },
})

-- vimado's keytables bind the chat key (#213), and this config has no vimado
root.keys(awful.key({ "Mod4" }, "g", vimado_ai.toggle))

-- Embed fl.textbox in a wibar so awful.prompt.run can grab keyboard input.
-- The textbox must be visible/attached to display the prompt cursor and accept keys.
awful.screen.connect_for_each_screen(function(s)
  s.mywibox = awful.wibar({ position = "top", screen = s })
  s.mywibox:setup {
    layout = wibox.layout.fixed.horizontal,
    fl and fl.textbox or wibox.widget.textbox(),
  }
end)

-- Signal that startup is complete (integration tests wait for this)
awful.spawn.easy_async("echo vimado_ai_test_ready", function() end)
