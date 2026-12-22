-- vimado/layouts/scroll.lua — the awesome layout around vimado.scroller (#608,
-- ADR 0027): a line's words side by side in columns on a strip past the
-- screen edge, the view following the focused word. One strip per tag, keyed
-- weakly; columns are client ids (vimado.compat.client_id) in mod+j order.
-- Off-strip clients are parked (#593 S0), never hidden or minimized: a rect
-- off every screen whose nearest screen is still the client's own, at its
-- column's size, so awful keeps c.screen and its tags (the word stays on its
-- line) and showing it again is a move only.
local scroller = require("vimado.scroller")
local edgetab = require("vimado.edgetab")
local cid = require("vimado.compat").client_id

local strips = setmetatable({}, { __mode = "k" })

local M = { name = "scroll" }

local function config() return require("vimado.config") end

-- the edge follows the live screen count (cut on one screen only); the tabs
-- (vimado/edgetabs.lua) are hit_min wide, so their width follows the density.
-- Left to right in both skins (ADR 0027 amended): the tasklist, the gutter
-- and h / l run that way, so the strip does too. On a portrait screen s the
-- strip runs top to bottom (#630, both skins), from its live geometry, so an
-- xrandr rotation flips it at the next arrange
local function opts(s)
  local palette = require("vimado.palette")
  local cfg = config().scroll
  return {
    rtl = false,
    vertical = s ~= nil and scroller.vertical(s.geometry),
    edge = scroller.edge(cfg.edge, screen.count()),
    tab = palette.metrics.hit_min,
    widths = cfg.widths,
    sidescrolloff = cfg.sidescrolloff,
  }
end
M.opts = opts

local function geometries()
  local geoms = {}
  for s in screen do geoms[s.index] = s.geometry end
  return geoms
end

function M.arrange(p)
  local s = screen[p.screen]
  -- the active line, not s.selected_tag (the lowest selected index)
  local t = require("vimado.aux").primary_tag(s)
  if not t then return end
  local st = strips[t] or scroller.new()
  strips[t] = st
  local ids, by_id = {}, {}
  for i, c in ipairs(p.clients) do ids[i], by_id[cid(c)] = cid(c), c end
  scroller.sync(st, ids)
  local wa, o = p.workarea, opts(s)
  -- the cursor: the focused client when it is on this strip, else the one
  -- last focused here, so a strip arranged from elsewhere keeps its view
  local f = client.focus
  if f and by_id[cid(f)] then st.cursor = cid(f) end
  if st.cursor and by_id[st.cursor] then scroller.follow(st, st.cursor, wa, o) end
  local out = scroller.layout(st, wa, o)
  local geoms = geometries()
  for id, c in pairs(by_id) do
    -- parked at its column's size: a row keeps the strip's width
    local w, h = out.widths[id], wa.height
    if o.vertical then w, h = wa.width, out.widths[id] end
    p.geometries[c] = out.rects[id] or scroller.park_rect(geoms, s.index, w, h)
  end
  -- what the edge tabs and the gutter's viewport mark read (#610); the
  -- gutter hears of a change (vimado/edgetabs.lua redraws on every arrange)
  out.area, out.edge, out.rtl, out.tab, out.clients = wa, o.edge, o.rtl, o.tab, by_id
  out.vertical = o.vertical
  out.first = ids[1]
  local shown = edgetab.shown(out)
  local key = shown and table.concat(out.before, " ") .. "|" .. table.concat(out.after, " ") or ""
  st.view = out
  if key ~= st.view_key then
    st.view_key = key
    awesome.emit_signal("vimado::strip", s, t)
  end
end

-- tag t's last arranged view (vimado.scroller.layout's out, plus area, edge,
-- rtl, vertical, tab, clients by id, first id) while t is in this layout, else nil
function M.view(t)
  local st = strips[t]
  if not st or t.layout ~= M then return nil end
  return st.view
end

-- the ids of t's words on screen, while some are hidden (the gutter's
-- viewport mark), else nil
function M.shown(t)
  local v = M.view(t)
  return v and edgetab.shown(v) or nil
end

-- the view keys (#609): the strip of s's active line when it is scroll, else nil
local function strip(s)
  if not s or require("awful").layout.get(s) ~= M then return end
  local t = require("vimado.aux").primary_tag(s)
  return t and strips[t], t
end

function M.active(s) return strip(s) ~= nil end

local function rearrange(s) require("awful").layout.arrange(s) end

-- scroll n columns toward the strip's end (n < 0: its start); a cursor pushed
-- off screen moves to the nearest column in view, and takes focus (whose
-- signal arranges). Strip order: its start is the left edge, the top one on a
-- vertical strip. axis: "horizontal" | "vertical" acts only on that axis's
-- strip (gh / gl, gk / gj); nil on either (an edge tab's tap)
function M.scroll(s, n, axis)
  local st = strip(s)
  if not st or not st.cursor then return false end
  local o = opts(s)
  if axis and (axis == "vertical") ~= o.vertical then return false end
  local cur = scroller.scroll(st, n, st.cursor, s.workarea, o)
  if cur ~= st.cursor then
    for _, c in ipairs(s.clients) do
      if cid(c) == cur then
        st.cursor = cur
        client.focus = c
        return true
      end
    end
  end
  rearrange(s)
  return true
end

-- where: "start" | "end" | "centre" (scroller.align)
function M.align(s, where)
  local st = strip(s)
  if not st or not st.cursor then return false end
  scroller.align(st, st.cursor, where, s.workarea, opts(s))
  rearrange(s)
  return true
end

-- whether s's strip runs top to bottom (#630)
function M.vertical(s) return scroller.vertical(s.geometry) end

-- the cursor's column: next preset wider (dir > 0) or narrower (a row's
-- height on a vertical strip)
function M.step_width(s, dir)
  local st = strip(s)
  if not st or not st.cursor then return false end
  scroller.step_width(st, st.cursor, dir, opts().widths)
  rearrange(s)
  return true
end

-- re-park every scroll line: a screen added, removed or resized moves the
-- far point (rule 4: a client whose rect does not change is not checked)
local function arrange_all()
  for s in screen do require("awful").layout.arrange(s) end
end

function M.setup()
  local awful, gears = require("awful"), require("gears")
  -- focusing a parked client neither moves it nor arranges (S0): the view
  -- follows the cursor through one arrange
  client.connect_signal("focus", function(c)
    if c.screen and awful.layout.get(c.screen) == M then awful.layout.arrange(c.screen) end
  end)
  -- a new word goes to the strip's end (the right), not awful's
  -- master place at its start; focus then scrolls the view to it
  client.connect_signal(require("vimado.compat").signal("manage"), function(c)
    if c.floating or not c.screen or awful.layout.get(c.screen) ~= M then return end
    if c.to_secondary_section then c:to_secondary_section() else awful.client.setslave(c) end
  end)
  local queued = false
  local function queue()
    if queued then return end
    queued = true
    gears.timer.delayed_call(function()
      queued = false
      arrange_all()
    end)
  end
  -- a line leaving the layout drops its viewport mark; one coming back
  -- marks again at its next arrange
  tag.connect_signal("property::layout", function(t)
    local st = strips[t]
    if st and st.view_key ~= nil and t.layout ~= M then
      st.view_key = nil
      awesome.emit_signal("vimado::strip", t.screen, t)
    end
  end)
  screen.connect_signal("added", queue)
  screen.connect_signal("removed", queue)
  screen.connect_signal("property::geometry", queue)
end

return M
