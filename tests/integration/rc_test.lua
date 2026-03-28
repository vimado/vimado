-- tests/integration/rc_test.lua
-- Minimal AwesomeWM config that loads fllowm against the mock Ollama.
-- Used by xvfb-run integration tests.

pcall(require, "luarocks.loader")

awful     = require("awful")     -- global: actions.lua references awful as a global
beautiful = require("beautiful") -- global: actions.lua (set_beautiful) references beautiful as a global
local gears     = require("gears")

beautiful.init(gears.filesystem.get_themes_dir() .. "default/theme.lua")

-- Basic screen setup
awful.layout.layouts = { awful.layout.suit.tile }
screen.connect_signal("request::desktop_decoration", function(s)
  awful.tag({ "1" }, s, awful.layout.layouts[1])
end)

-- Load fllowm pointing at mock Ollama on port 19999
local fllowm = require("fllowm")
fllowm.setup({
  keybinding = { "Mod4", "F1" },
  widget     = { type = "full" },
  ollama = {
    host  = "127.0.0.1",
    port  = 19999,
    model = "mock",
  },
})

-- Signal that startup is complete (integration tests wait for this)
awful.spawn.easy_async("echo fllowm_test_ready", function() end)
