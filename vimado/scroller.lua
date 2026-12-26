-- vimado/scroller.lua — the scroll layout's strip (#607, epic #593, ADR 0027): a
-- line's words side by side in columns, one client id per column in mod+j
-- order, each with a width fraction; the view is a px offset into the strip,
-- kept per tag (S3 keeps one state per tag). Strip coordinates run from the
-- strip's start; screen rects can be mirrored for right to left (rtl; both
-- skins run left to right since ADR 0027's amendment). The vertical axis
-- (#630, a portrait screen) is the same strip turned: the area is transposed
-- on the way in and the rects on the way out, so "width" below is a column's
-- length along the strip (a row's height when vertical); it runs top to bottom
-- in both skins and never mirrors.
-- Edges: "tabs" (default) shows only whole columns and, once the strip
-- overflows, reserves `tab` px at each edge for vimado's edge tabs; "cut" shows
-- every column that meets the screen, cut by its edge. Off-screen columns are
-- parked at `park_point`. Pure; vimado/layouts/scroll.lua is the awesome layout.
local luacompat = require("vimado.luacompat")
local M = {}

M.FRACS = { 1 / 3, 1 / 2, 2 / 3 } -- niri's preset column widths
M.FRAC = 1 / 2 -- a new column's width
M.FAR = 30000 -- park distance: X11 window origins are int16

local EPS = 1e-6

-- x <-> y, width <-> height
local function transpose(r) return { x = r.y, y = r.x, width = r.height, height = r.width } end

-- an area in strip terms: the strip runs along its width
local function along(area, opts)
  return (opts and opts.vertical) and transpose(area) or area
end

local function clampfrac(f) return math.max(EPS, math.min(1, f or M.FRAC)) end

function M.new() return { ids = {}, widths = {}, offset = 0 } end

-- the line's clients now, in mod+j order: gone ids drop their widths, new ones
-- get `frac` (default M.FRAC)
function M.sync(st, ids, frac)
  local widths = {}
  st.ids = {}
  for i, id in ipairs(ids) do
    st.ids[i] = id
    widths[id] = st.widths[id] or clampfrac(frac)
  end
  st.widths = widths
  return st
end

-- the next preset in `fracs` (default M.FRACS) wider (dir > 0) or narrower than
-- id's width; none: unchanged. -> the width
function M.step_width(st, id, dir, fracs)
  local cur = st.widths[id]
  if not cur then return nil end
  local pick
  for _, f in ipairs(fracs or M.FRACS) do
    if dir > 0 and f > cur + EPS and (not pick or f < pick) then pick = f end
    if dir < 0 and f < cur - EPS and (not pick or f > pick) then pick = f end
  end
  if pick then st.widths[id] = clampfrac(pick) end
  return st.widths[id]
end

-- columns in strip px for unit width u -> cols, strip length
local function columns(st, u)
  local cols, x = {}, 0
  for i, id in ipairs(st.ids) do
    -- floor: presets summing to 1 always fit the unit
    local w = math.max(1, math.floor(st.widths[id] * u + EPS))
    cols[i] = { id = id, x = x, width = w }
    x = x + w
  end
  return cols, x
end

-- the strip measured for `area`: unit (fractions are of it: the area less both
-- tabs once the strip overflows, so widths stay put while scrolling), tab
-- width, columns, length; st.offset rescaled to the unit and clamped so no
-- blank shows while words are hidden
local function measure(st, area, opts)
  opts = opts or {}
  local W = area.width
  local u, t = W, 0
  local cols, total = columns(st, u)
  local tab = opts.edge ~= "cut" and opts.tab or 0
  if total > W and tab > 0 then
    t = math.min(tab, math.floor((W - 1) / 2))
    u = W - 2 * t
    cols, total = columns(st, u)
  end
  local off = st.offset or 0
  if st.unit and st.unit ~= u then off = math.floor(off * u / st.unit + 0.5) end
  st.offset, st.unit = math.max(0, math.min(off, total - u)), u
  local index = {}
  for i, c in ipairs(cols) do index[c.id] = i end
  return { cols = cols, total = total, unit = u, tab = t, index = index }
end

local function set_offset(st, m, off)
  st.offset = math.max(0, math.min(math.floor(off), m.total - m.unit))
  return st.offset
end

-- scroll just enough to show the cursor's column and up to `sidescrolloff`
-- columns either side (fewer when they do not fit). -> offset
function M.follow(st, cursor, area, opts)
  local m = measure(st, along(area, opts), opts)
  local i = m.index[cursor]
  if not i then return st.offset end
  local cols, n = m.cols, #m.cols
  local lo, hi
  for k = math.max(0, (opts and opts.sidescrolloff) or 0), 0, -1 do
    lo, hi = math.max(1, i - k), math.min(n, i + k)
    if cols[hi].x + cols[hi].width - cols[lo].x <= m.unit then break end
  end
  local a, b = cols[lo].x, cols[hi].x + cols[hi].width
  if a < st.offset then return set_offset(st, m, a) end
  if b > st.offset + m.unit then return set_offset(st, m, b - m.unit) end
  return st.offset
end

-- put the cursor's column at the view's "start" or "end" edge, or "centre" it
-- (vim's zs / ze, gm). -> offset
function M.align(st, cursor, where, area, opts)
  local m = measure(st, along(area, opts), opts)
  local c = m.cols[m.index[cursor] or 0]
  if not c then return st.offset end
  if where == "start" then return set_offset(st, m, c.x) end
  if where == "end" then return set_offset(st, m, c.x + c.width - m.unit) end
  return set_offset(st, m, c.x + (c.width - m.unit) / 2)
end

-- scroll n columns toward the strip's end (n > 0) or start; a cursor left
-- outside the view moves to the nearest whole column in it. -> cursor
function M.scroll(st, n, cursor, area, opts)
  local m = measure(st, along(area, opts), opts)
  local cols = m.cols
  for _ = 1, math.abs(n) do
    local to
    for _, c in ipairs(cols) do
      if n > 0 and c.x > st.offset then to = c.x break end
      if n < 0 and c.x < st.offset then to = c.x end
    end
    if not to then break end
    set_offset(st, m, to)
  end
  local i = m.index[cursor]
  if not i then return cursor end
  local lo, hi = st.offset, st.offset + m.unit
  local function inside(c) return c.x >= lo and c.x + c.width <= hi end
  if inside(cols[i]) then return cursor end
  local step = cols[i].x < lo and 1 or -1
  for j = i, step > 0 and #cols or 1, step do
    if inside(cols[j]) then return cols[j].id end
  end
  return cursor
end

-- the strip on `area` ({x, y, width, height}) at st.offset; opts: rtl, edge
-- ("tabs" | "cut"), tab (px), sidescrolloff, vertical (rows top to bottom;
-- rtl is ignored). -> {
--   rects  = { [id] = rect } on screen (whole height; whole width if vertical),
--   before = ids hidden toward the strip's start, nearest first,
--   after  = ids hidden toward its end, nearest first,
--   cut    = { [id] = true } shown but straddling an edge ("cut" only),
--   widths = { [id] = px } every column's width, a row's height when vertical
--            (a parked client keeps its own),
-- }; a tab is drawn on a side whose list is not empty ("tabs" only)
function M.layout(st, area, opts)
  opts = opts or {}
  local screen_area = area
  area = along(area, opts)
  local m = measure(st, area, opts)
  local off, t, cut = st.offset, m.tab, opts.edge == "cut"
  -- the start tab shows once anything lies before the view, the end tab once
  -- the strip runs past what is left
  local shift = off > 0 and t or 0
  local len = area.width - shift
  if off + len < m.total then len = len - t end
  local out = { rects = {}, before = {}, after = {}, cut = {}, widths = {} }
  for _, c in ipairs(m.cols) do
    out.widths[c.id] = c.width
    local a, b = c.x - off, c.x + c.width - off
    local whole = a >= 0 and b <= len
    local meets = a < len and b > 0
    if whole or (cut and meets) then
      local lx = shift + a
      local r = { x = area.x + lx, y = area.y, width = c.width, height = area.height }
      if opts.vertical then
        r = transpose(r)
      elseif opts.rtl then
        r.x = screen_area.x + screen_area.width - lx - c.width
      end
      out.rects[c.id] = r
      if not whole then out.cut[c.id] = true end
    elseif a < 0 then
      table.insert(out.before, 1, c.id)
    else
      out.after[#out.after + 1] = c.id
    end
  end
  return out
end

-- awesome (4.3 and somewm, #593 S0): a client keeps c.screen while its rect
-- meets that screen, else takes the screen nearest its rect's top-left (the
-- first wins a tie) and awful retags it. Squared distance from (x, y) to g:
local function d2(g, x, y)
  local dx = x < g.x and g.x - x or (x >= g.x + g.width and x - g.x - g.width + 1 or 0)
  local dy = y < g.y and g.y - y or (y >= g.y + g.height and y - g.y - g.height + 1 or 0)
  return dx * dx + dy * dy
end

local function nearest(geoms, x, y)
  local best, bd
  for i, g in ipairs(geoms) do
    local d = d2(g, x, y)
    if not bd or d < bd then best, bd = i, d end
  end
  return best
end

-- where to park screen `own`'s off-strip clients, geoms = screen geometries
-- by index: the first of below / above / left / right of it at M.FAR whose
-- nearest screen is its own. -> x, y; nil when boxed in on all four sides
function M.park_point(geoms, own)
  local g = geoms[own]
  if not g then return nil end
  for _, p in ipairs({ { g.x, M.FAR }, { g.x, -M.FAR }, { -M.FAR, g.y }, { M.FAR, g.y } }) do
    if nearest(geoms, p[1], p[2]) == own then return p[1], p[2] end
  end
  return nil
end

-- the rect a client of width w, height h is parked at, on screen `own`: at
-- park_point, else (boxed in) its bottom row on the screen's top row, behind
-- the bar, which keeps the screen since the rect still meets it
function M.park_rect(geoms, own, w, h)
  local x, y = M.park_point(geoms, own)
  if not x then
    local g = geoms[own]
    x, y = g.x, g.y - h + 1
  end
  return { x = x, y = y, width = w, height = h }
end

-- the `scroll` knob (ADR 0027): { edge = "tabs" | "cut",
-- widths = {fraction,...}, sidescrolloff = integer }
M.KEYS = { edge = true, widths = true, sidescrolloff = true }
M.EDGES = { tabs = true, cut = true }
function M.check(over, cfg)
  if (over ~= nil and type(over) ~= "table") or type(cfg) ~= "table" then
    return "'scroll' must be a table, like { edge = \"tabs\" }"
  end
  for k in pairs(over or {}) do
    if not M.KEYS[k] then
      return ("unknown key 'scroll.%s' (one of: edge, widths, sidescrolloff)"):format(tostring(k))
    end
  end
  if not M.EDGES[cfg.edge] then return "'scroll.edge' must be one of: cut, tabs" end
  local widths = cfg.widths
  if widths ~= nil then
    if type(widths) ~= "table" then
      return "'scroll.widths' must be a list of fractions, like { 1/3, 1/2, 2/3 }"
    end
    local n = 0
    for k in pairs(widths) do
      if type(k) ~= "number" or not luacompat.is_integer(k) or k < 1 then
        return "'scroll.widths' must be a list of fractions, like { 1/3, 1/2, 2/3 }"
      end
      n = n + 1
    end
    if n == 0 or n ~= #widths then
      return "'scroll.widths' must contain at least one fraction"
    end
    for i, w in ipairs(widths) do
      if type(w) ~= "number" or w <= 0 or w > 1 then
        return ("'scroll.widths[%d]' must be a fraction > 0 and <= 1"):format(i)
      end
    end
  end
  if cfg.sidescrolloff ~= nil then
    if luacompat.math_type(cfg.sidescrolloff) ~= "integer" or cfg.sidescrolloff < 0 then
      return "'scroll.sidescrolloff' must be a whole number, 0 or more"
    end
  end
end

-- the strip's axis follows the live screen geometry (#630): a screen taller
-- than it is wide runs it top to bottom
function M.vertical(geo) return geo.height > geo.width end

-- "cut" holds on one screen only (decision 2): with several, a straddling
-- column would show on the neighbour head
function M.edge(cfg_edge, nscreens)
  return (cfg_edge == "cut" and nscreens == 1) and "cut" or "tabs"
end

return M
