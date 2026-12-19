-- vimado/layouts.lua — maps awesome layout names (vimado.settings.LAYOUTS) to
-- AwesomeWM layouts, and exposes glyph/label helpers keyed on the engine's
-- layout .name.
local awful = require("awful")
local glyphs = require("vimado.glyphs")

local M = {}

local suit = awful.layout.suit

-- config name -> AwesomeWM layout object
M.by_name = {
  scroll     = require("vimado.layouts.scroll"),  -- vimado's own, new lines' default (ADR 0027)
  tile       = suit.tile,
  tileleft   = suit.tile.left,
  tilebottom = suit.tile.bottom,
  -- fair ("fairv") tiles side-by-side columns; fair.horizontal ("fairh")
  -- stacks rows
  fair       = suit.fair,
  fairh      = suit.fair.horizontal,
  bsp        = require("vimado.layouts.bsp"),  -- vimado's own (#17)
  spiral     = suit.spiral,
  dwindle    = suit.spiral.dwindle,
  max        = suit.max,
}

-- ordered list registered with awesome (mod+space cycle order)
M.list = {
  M.by_name.scroll, M.by_name.tile, M.by_name.tileleft, M.by_name.tilebottom, M.by_name.fair,
  M.by_name.fairh, M.by_name.bsp, M.by_name.spiral, M.by_name.dwindle, M.by_name.max,
  -- not config names (tags can't start on them): the switcher spec lists them
  suit.max.fullscreen, suit.floating,
}

function M.resolve(name) return M.by_name[name] or awful.layout.suit.tile end
function M.glyph(layout) return glyphs.layout[layout.name] or "田" end
function M.label(layout) return glyphs.layout_name[layout.name] or layout.name end

return M
