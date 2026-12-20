-- vimado/layouts/scroll.lua — the awesome layout around vimado.scroller (#608,
-- ADR 0027): a line's words side by side in columns on a strip past the
-- screen edge, the view following the focused word. One strip per tag, keyed
-- weakly; columns are client ids (vimado.compat.client_id) in mod+j order.
-- Off-strip clients are parked (#593 S0), never hidden or minimized: a rect
-- off every screen whose nearest screen is still the client's own, at its
-- column's size, so awful keeps c.screen and its tags (the word stays on its
-- line) and showing it again is a move only.
local scroller = require("vimado.scroller")
local cid = require("vimado.compat").client_id

local strips = setmetatable({}, { __mode = "k" })

local M = { name = "scroll" }

local function config() return require("vimado.config") end

local function opts()
  return {
    rtl = require("vimado.palette").skin == "manga",
    edge = scroller.edge(config().scroll.edge, screen.count()),
    tab = 0, -- S5 (#610) draws the edge tabs and reserves their width
  }
end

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
  local wa, o = p.workarea, opts()
  -- the cursor: the focused client when it is on this strip, else the one
  -- last focused here, so a strip arranged from elsewhere keeps its view
  local f = client.focus
  if f and by_id[cid(f)] then st.cursor = cid(f) end
  if st.cursor and by_id[st.cursor] then scroller.follow(st, st.cursor, wa, o) end
  local out = scroller.layout(st, wa, o)
  local geoms = geometries()
  for id, c in pairs(by_id) do
    p.geometries[c] = out.rects[id]
      or scroller.park_rect(geoms, s.index, out.widths[id], wa.height)
  end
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
-- signal arranges). Strip order, not screen side: the layout mirrors for manga
function M.scroll(s, n)
  local st = strip(s)
  if not st or not st.cursor then return false end
  local cur = scroller.scroll(st, n, st.cursor, s.workarea, opts())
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
  scroller.align(st, st.cursor, where, s.workarea, opts())
  rearrange(s)
  return true
end

-- the cursor's column: next preset wider (dir > 0) or narrower
function M.step_width(s, dir)
  local st = strip(s)
  if not st or not st.cursor then return false end
  scroller.step_width(st, st.cursor, dir)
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
  -- a new word goes to the strip's end (ADR 0027: manga's left), not awful's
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
  screen.connect_signal("added", queue)
  screen.connect_signal("removed", queue)
  screen.connect_signal("property::geometry", queue)
end

return M
