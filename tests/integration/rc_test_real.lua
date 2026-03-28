-- tests/integration/rc_test_real.lua
-- Minimal AwesomeWM config that loads fllowm against the REAL Ollama.
-- Used by run_real.sh integration tests.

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

-- Load fllowm pointing at real Ollama on port 11434
local fllowm = require("fllowm")
fllowm.setup({
  keybinding = { "Mod4", "F1" },
  ollama = {
    host    = "127.0.0.1",
    port    = 11434,
    model   = "llama3.2:3b",
    timeout = 60,
  },
})

-- Signal that startup is complete (integration tests wait for this)
awful.spawn.easy_async("echo fllowm_test_ready", function() end)
