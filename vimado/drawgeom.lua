-- vimado/drawgeom.lua — the geometry vimado/draw's primitives paint (#387): pure,
-- so busted checks it and both backends (a 4.3 draw, a somewm surface) share it.
local G = {}

-- a dot centred in a w x h box: filled to its edge, or a ring of line width
-- `ring` whose stroke stays inside the box. -> cx, cy, r
function G.dot(w, h, ring)
  local r = math.min(w, h) / 2
  if ring then r = r - ring / 2 end
  return w / 2, h / 2, r
end

-- a horizontal rule through the middle of an h-tall box -> y
function G.rule_y(h) return h / 2 end

-- a square `unit`-sized drawing fitted and centred in a w x h box -> tx, ty, s
-- (translate by tx, ty, then scale by s)
function G.unit_fit(w, h, unit)
  local s = math.min(w, h) / unit
  return (w - unit * s) / 2, (h - unit * s) / 2, s
end

-- sparkline bars: `heights` (oldest first) as bars `bw` wide, `gap` apart, in
-- n slots, newest on the right, standing on the bottom of an h-tall box.
-- -> list of { x, y, w, h }
function G.spark_bars(heights, n, bw, gap, h)
  local x0 = (n - #heights) * (bw + gap)
  local out = {}
  for i, bh in ipairs(heights) do
    out[i] = { x0 + (i - 1) * (bw + gap), h - bh, bw, bh }
  end
  return out
end

-- a sparkline's box for n slots -> w
function G.spark_width(n, bw, gap) return n * (bw + gap) - gap end

return G
