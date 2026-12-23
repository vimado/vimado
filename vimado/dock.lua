-- vimado/dock.lua — dock a floating client to a screen edge (#646, ADR 0028): the
-- geometry flush to an edge of the workarea, the strut that keeps the layouts
-- off it, the resize anchored at the docked edge, the persisted state string
-- and the `dock` knob's check. Pure: no AwesomeWM requires; vimado/docker.lua
-- applies it. Geometry is awesome's: x / y are the border's outer corner,
-- width / height exclude the border (bw, drawn outside them).
local M = {}

M.EDGES = { left = true, right = true, top = true, bottom = true }
-- the dock's size as a fraction of the free span, bounds of the knob
M.MIN_SIZE, M.MAX_SIZE = 0.05, 0.95

local function sorted_keys(t)
  local ks = {}
  for k in pairs(t) do ks[#ks + 1] = k end
  table.sort(ks)
  return ks
end

-- over: the user's `dock` part (unknown keys), cfg: the merged one -> nil, or the error naming the key
function M.check(over, cfg)
  local known = { size = true, snap = true }
  for _, k in ipairs(sorted_keys(over or {})) do
    if not known[k] then
      return ("unknown key 'dock.%s' (one of: %s)"):format(k, table.concat(sorted_keys(known), ", "))
    end
  end
  local n = cfg.size
  if type(n) ~= "number" or n ~= n or n < M.MIN_SIZE or n > M.MAX_SIZE then
    return ("'dock.size' must be a number from %s to %s (a fraction of the workarea)"):format(M.MIN_SIZE, M.MAX_SIZE)
  end
  if type(cfg.snap) ~= "boolean" then return "'dock.snap' must be true or false" end
end

-- Mouse snap (#653): the edge a dropped client is within `dist` px of, or nil. geo is the
-- client's geometry (bw: its border), areas the rects it may snap to (the workarea, the
-- screen), whose edges count alike; the nearest wins, a tie goes left, right, top, bottom.
-- A client dragged well past an edge (|gap| > dist) is not near it.
function M.snap_edge(geo, bw, areas, dist)
  local x0, y0 = geo.x, geo.y
  local x1, y1 = x0 + geo.width + 2 * bw, y0 + geo.height + 2 * bw
  local best, best_d
  for _, a in ipairs(areas) do
    local gaps = {
      { "left", x0 - a.x }, { "right", a.x + a.width - x1 },
      { "top", y0 - a.y }, { "bottom", a.y + a.height - y1 },
    }
    for _, g in ipairs(gaps) do
      local d = math.abs(g[2])
      if d <= dist and (not best_d or d < best_d) then best, best_d = g[1], d end
    end
  end
  return best
end

-- What a mouse drop does to a client (#669): own = its dock edge (nil: no dock), placed = the
-- geometry the dock was last placed at, snap = the `dock.snap` knob. -> an edge to dock to,
-- "undock", or nil (nothing changes). A dock dropped within `dist` of where it was placed
-- along its own axis stays (settle puts it flush again); farther, it docks to a nearer edge
-- when snapping, else gives its strip back. Placed, not the workarea: that one still holds the
-- dock's own strut when the drop is read.
function M.drop(own, geo, placed, bw, areas, dist, snap)
  local near = M.snap_edge(geo, bw, areas, dist)
  if not (own and placed) then return snap and near or nil end
  local gap = ({ left = geo.x - placed.x, right = geo.x + geo.width - placed.x - placed.width,
                 top = geo.y - placed.y, bottom = geo.y + geo.height - placed.y - placed.height })[own]
  if gap and math.abs(gap) <= dist then return nil end
  if snap and near then return near end
  return "undock"
end

-- which axis an edge's size runs along: left / right take a width, top / bottom a height
local function horizontal(edge)
  if edge == "left" or edge == "right" then return true end
  if edge == "top" or edge == "bottom" then return false end
  error("dock: no edge " .. tostring(edge), 3)
end

-- the outer size of geo (border included) across `edge`: the dock's extent
function M.extent(geo, edge, bw)
  return (horizontal(edge) and geo.width or geo.height) + 2 * bw
end

-- `area` with its `edge` moved out by n px (in for a negative n): somewm's pass
-- gives the docks' reserves back to the workarea, then takes each placed one (#742)
function M.grow(area, edge, n)
  local h = horizontal(edge)
  local a = { x = area.x, y = area.y, width = area.width, height = area.height }
  if h then a.width = a.width + n else a.height = a.height + n end
  if edge == "left" then a.x = a.x - n elseif edge == "top" then a.y = a.y - n end
  return a
end

-- extent <-> fraction of `area` (the workarea without the dock's own strut)
function M.fraction(extent, edge, area)
  return extent / (horizontal(edge) and area.width or area.height)
end
function M.extent_of(fraction, edge, area)
  return math.floor((horizontal(edge) and area.width or area.height) * fraction + 0.5)
end

-- The geometry flush to `edge` of `area` over its whole other axis, `extent`
-- px outer (never beyond the area, never below one border pair + 1 px).
function M.geometry(edge, area, extent, bw)
  local h = horizontal(edge)
  local span = h and area.width or area.height
  extent = math.max(2 * bw + 1, math.min(extent, span))
  local inner = extent - 2 * bw
  if h then
    return { x = edge == "left" and area.x or area.x + area.width - extent, y = area.y,
             width = inner, height = area.height - 2 * bw }
  end
  return { x = area.x, y = edge == "top" and area.y or area.y + area.height - extent,
           width = area.width - 2 * bw, height = inner }
end

-- The strut: the distance from the screen's edge (`sg`, its geometry) to the dock's far edge,
-- border included, since struts combine by max from the screen edge, not by sum.
function M.strut(edge, geo, bw, sg)
  if edge == "left" then return geo.x + geo.width + 2 * bw - sg.x end
  if edge == "right" then return sg.x + sg.width - geo.x end
  if edge == "top" then return geo.y + geo.height + 2 * bw - sg.y end
  if edge == "bottom" then return sg.y + sg.height - geo.y end
  error("dock: no edge " .. tostring(edge), 2)
end

-- awesome's struts table with `value` on `edge`; no edge: all zero
function M.struts(edge, value)
  local t = { left = 0, right = 0, top = 0, bottom = 0 }
  if edge then t[edge] = value end
  return t
end

-- Resize along the dock's axis, anchored at the docked edge: H / L narrow / widen a
-- left or right dock, K / J shorten / lengthen a top or bottom one. The perpendicular
-- keys do nothing (the dock spans that axis). Never below `min` px (a smaller dock
-- keeps its size). dir: left | right | up | down (clientgeom's).
function M.resize(geo, edge, dir, n, step, min, bw)
  local h = horizontal(edge)
  local sign
  if h and dir == "left" then sign = -1
  elseif h and dir == "right" then sign = 1
  elseif not h and dir == "up" then sign = -1
  elseif not h and dir == "down" then sign = 1
  else return geo end
  local size = h and geo.width or geo.height
  local v = size + sign * n * step
  if sign < 0 then v = math.max(v, math.min(min, size)) end
  local out = { x = geo.x, y = geo.y, width = geo.width, height = geo.height }
  if h then
    out.width = v
    if edge == "right" then out.x = geo.x + geo.width - v end
  else
    out.height = v
    if edge == "bottom" then out.y = geo.y + geo.height - v end
  end
  return out
end

-- ── the state a client carries, and awesome.restart() keeps ("edge:fraction:seq:extent") ──
-- seq orders the docks of one edge: the second goes beside the first. fraction is what
-- another screen takes; extent (px) is what a restart places again, before the workarea
-- (the gutter, the bars) is back to the size it had.
function M.encode(st)
  return ("%s:%.4f:%d:%d"):format(st.edge, st.fraction, st.seq, st.extent or 0)
end

-- s (any value) -> { edge, fraction, seq, extent? }, or nil for "", nil and anything malformed
function M.decode(s)
  if type(s) ~= "string" then return nil end
  local edge, f, seq, ext = s:match("^(%a+):([%d.]+):(%d+):(%d+)$")
  f, seq, ext = tonumber(f), tonumber(seq), tonumber(ext)
  if not (edge and M.EDGES[edge] and f and seq) then return nil end
  return { edge = edge, fraction = math.max(M.MIN_SIZE, math.min(M.MAX_SIZE, f)), seq = seq,
           extent = ext and ext > 0 and ext or nil }
end

-- the docks in the order they are placed: [{ key, st }] by seq (ties: key)
function M.order(docks)
  local list = {}
  for _, d in ipairs(docks) do list[#list + 1] = d end
  table.sort(list, function(a, b)
    if a.st.seq ~= b.st.seq then return a.st.seq < b.st.seq end
    return tostring(a.key) < tostring(b.key)
  end)
  return list
end

-- the next seq after the docks' (an empty list: 1)
function M.next_seq(docks)
  local n = 0
  for _, d in ipairs(docks) do n = math.max(n, d.st.seq) end
  return n + 1
end

-- a client the dock leaves alone: its strut stays as it is while it covers the screen
function M.skips(c)
  return c.fullscreen or c.maximized or c.maximized_horizontal or c.maximized_vertical or false
end

return M
