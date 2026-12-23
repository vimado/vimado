-- The side gutter's drawn width (#721). The bar is as wide as its widest line
-- row (a line of `minimap.cols` cells widens it, #704), so the clearances
-- (registration marks, page mark, desk inset, stamp) read what vimado/sidebar.lua
-- measured, not metrics.sidebar_width. Pure.
local palette = require("vimado.palette")

local G = {}

-- the bar's width: `min` (metrics.sidebar_width) or the widest of `widths`
-- (a table of row widths, any keys; nil / non-numbers skipped)
function G.fit(min, widths)
  local w = min
  for _, n in pairs(widths or {}) do
    if type(n) == "number" and n > w then w = n end
  end
  return w
end

-- the side gutter's width on screen `s`: what sidebar.lua last set, until its
-- first layout the metrics minimum
function G.width(s)
  return (s and s.vimado_gutter_w) or palette.metrics.sidebar_width
end

return G
