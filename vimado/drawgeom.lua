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

-- center(total, left, right, want, gap) -> x, width of the title in a bar
-- `total` wide whose edge groups are `left` and `right` wide. The title is
-- centred over the whole bar, so both sides keep the wider group's clearance
-- (+ gap); a title wider than the room left is cut to it (ellipsized).
function G.center(total, left, right, want, gap)
  local side = math.max(left, right) + gap
  local w = math.max(0, math.min(want, total - 2 * side))
  return math.floor((total - w) / 2), w
end

-- a text `th` tall in an h-tall box, as awesome's textbox sets it: valign
-- "top" | "center" | "bottom" -> y offset
function G.valign(valign, h, th)
  if valign == "center" then return (h - th) / 2 end
  if valign == "bottom" then return h - th end
  return 0
end

-- a horizontal rule through the middle of an h-tall box -> y
function G.rule_y(h) return h / 2 end

-- a square `unit`-sized drawing fitted and centred in a w x h box -> tx, ty, s
-- (translate by tx, ty, then scale by s)
function G.unit_fit(w, h, unit)
  local s = math.min(w, h) / unit
  return (w - unit * s) / 2, (h - unit * s) / 2, s
end

-- the launcher mark, ビ (#848, design FullGutter 6), in a 24-unit box. manga
-- strokes MARK_BODY's polylines at MARK_STROKE (butt caps, miter joins) and
-- fills MARK_TICKS; nahui draws the `launcher` line icon. `scale` is px per
-- unit; the manga stroke snaps to whole px, at least 2, as drawn.
G.MARK_UNIT = 24
G.MARK_BODY = {
  { { 3.82, 5.45 }, { 3.82, 19.09 }, { 18.55, 19.09 } },
  { { 3.82, 12.55 }, { 13.09, 12.55 } },
}
G.MARK_TICKS = {
  { { 12.4, 2.18 }, { 14.9, 2.18 }, { 16.6, 8.73 }, { 14.1, 8.73 } },
  { { 17.3, 2.18 }, { 19.8, 2.18 }, { 21.5, 8.73 }, { 19, 8.73 } },
}
G.MARK_STROKE = 3.5
function G.mark_stroke(scale)
  return math.max(2, math.floor(G.MARK_STROKE * scale + 0.5))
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

-- the box x1,y1..x2,y2 turned by `angle` (radians, cairo's clockwise) around
-- the origin -> the upright box around it, x1, y1, x2, y2
function G.tilted(x1, y1, x2, y2, angle)
  local c, s = math.cos(angle), math.sin(angle)
  local xs, ys = {}, {}
  for i, p in ipairs({ { x1, y1 }, { x2, y1 }, { x1, y2 }, { x2, y2 } }) do
    xs[i], ys[i] = p[1] * c - p[2] * s, p[1] * s + p[2] * c
  end
  return math.min(xs[1], xs[2], xs[3], xs[4]), math.min(ys[1], ys[2], ys[3], ys[4]),
    math.max(xs[1], xs[2], xs[3], xs[4]), math.max(ys[1], ys[2], ys[3], ys[4])
end

-- a sparkline's box for n slots -> w
function G.spark_width(n, bw, gap) return n * (bw + gap) - gap end

return G
