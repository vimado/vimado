-- The side gutter's drawn width (#721). The bar is as wide as its widest line
-- row (a line of `minimap.cols` cells widens it, #704), so the clearances
-- (registration marks, page mark, desk inset, stamp) read what vimado/sidebar.lua
-- measured, not metrics.sidebar_width. `gutter = "auto"` (#765): shown on a
-- screen with two or more lines that hold clients; Zb pins. Pure.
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

-- the `gutter` knob: true | false | "auto"; an error string or nil
function G.check(v)
  if type(v) == "boolean" or v == "auto" then return nil end
  return ("'gutter' must be true, false or \"auto\", got %s"):format(tostring(v))
end

-- how many of `counts` (clients per line, a list) hold a client
function G.held(counts)
  local n = 0
  for _, k in ipairs(counts) do if k > 0 then n = n + 1 end end
  return n
end

-- auto's own choice: shown with two or more held lines
function G.auto(held) return held >= 2 end

-- is the gutter shown? `knob` the gutter knob, `pin` the screen's Zb choice
-- (nil = none), `held` its lines with clients
function G.want(knob, pin, held)
  if knob ~= "auto" then return knob end
  if pin ~= nil then return pin end
  return G.auto(held)
end

-- Zb under auto: the new pin. Every Zb flips what shows: a pin auto
-- disagrees with is dropped (back to auto), else the flip is pinned.
function G.zb(pin, shown, held)
  if pin ~= nil and pin ~= G.auto(held) then return nil end
  return not shown
end

return G
