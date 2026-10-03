-- vimado/layouts.lua — maps mockup layout names to AwesomeWM layouts, and
-- exposes glyph/label helpers keyed on the engine's layout .name.
local awful = require("awful")
local glyphs = require("vimado.glyphs")

local M = {}

-- mockup name -> AwesomeWM layout object
M.by_name = {
  master     = awful.layout.suit.tile,
  -- fair ("fairv") tiles side-by-side columns; fair.horizontal ("fairh")
  -- stacks rows. Keep in step with glyphs.layout / glyphs.layout_name.
  bsp        = awful.layout.suit.fair.horizontal,
  dwindle    = awful.layout.suit.spiral.dwindle,
  spiral     = awful.layout.suit.spiral,
  ["cols-2"] = awful.layout.suit.fair,
  mono       = awful.layout.suit.max,
}

-- ordered list registered with awesome (mod+space cycle order)
M.list = {
  awful.layout.suit.tile,
  awful.layout.suit.fair.horizontal,
  awful.layout.suit.spiral.dwindle,
  awful.layout.suit.spiral,
  awful.layout.suit.fair,
  awful.layout.suit.max,
}

function M.resolve(name) return M.by_name[name] or awful.layout.suit.tile end
function M.glyph(layout) return glyphs.layout[layout.name] or "田" end
function M.label(layout) return glyphs.layout_name[layout.name] or layout.name end

return M
