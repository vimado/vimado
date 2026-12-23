-- A modular vimado config: the knobs live in modules beside this file (#648).
-- require("mine.x") loads examples/modular/mine/x.lua (or mine/x/init.lua); vimado.* stays vimado's own.
-- Try it without installing:  VIMADO_CONFIG=examples/modular/config.lua bin/test-xephyr.sh
-- Modules only return tables and functions: this file is loaded again on every save check
-- (reload_on_save), so nothing there may spawn, connect signals or build widgets.
return {
  theme = "manga-kami",
  terminal = "kitty",

  scratch = require("mine.scratch"),   -- ` then a key
  keys = require("mine.keys"),         -- globals
  line_rules = require("mine.lines"),

  -- a cell of our own (#655), placed by name in the bar's right side (#650).
  -- A list replaces its default whole: this is the default `right` plus "load" before the tray.
  cells = require("mine.cells"),
  wibar = { right = { "load", "sys", "tray", "palette", "osk", "kbd", "agent", "ai", "clock" } },
}
