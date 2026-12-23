-- vimado/docker.lua — dock a floating client to a screen edge (#646, ADR 0028) at
-- runtime. vimado sets the strut itself (never c.dockable: its strut ignores the
-- bars and loses the gutter); the layouts read the shrunk workarea. A dock is
-- an ordinary floating word on its line: a cut hides it (the strut follows
-- visibility, awesome's), minimize, another line, fullscreen need no code here.
-- State: one awful.client.property, persisted, "edge:fraction:seq" (vimado/dock.lua),
-- as vimado/scratchpad.lua keeps its own; manage docks such a client again after
-- awesome.restart(), which keeps the strut but not the placement.
-- Every dock of a screen is placed in one pass in `seq` order (the second goes
-- beside the first), on the workarea without the docks' own struts, whenever
-- that workarea changes (gutter width, Zb, zen, a screen move, a resize).
local awful = require("awful")
local beautiful = require("beautiful")
local gears = require("gears")
local dock = require("vimado.dock")
local compat = require("vimado.compat")

local M = {}

local PROP = "vimado_dock"
local connected = false
M.PASSES = 4  -- at most, per settle
local settling = false  -- the pass's own strut changes emit property::workarea

local function bw_of(c) return c.border_width or beautiful.border_width or 0 end

-- c -> its dock state, or nil
function M.of(c)
  return dock.decode(awful.client.property.get(c, PROP))
end

-- c.vimado_docked mirrors the state for vimado/clientprops.lua and the minimap (#651): a plain
-- field emits property::vimado_docked, and the persisted property is unread after a restart
local function set(c, st)
  awful.client.property.set(c, PROP, st and dock.encode(st) or "")
  c.vimado_docked = st and true or nil
end

-- docks vimado has taken over: a client of the last run waits for its manage to finish, since its
-- border and the rules' placement come after the first signals (a pass then would shrink it)
local ready = setmetatable({}, { __mode = "k" })

local function docks_on(s)
  local list = {}
  for _, c in ipairs(client.get(s)) do
    local st = c.valid and ready[c] and M.of(c)
    if st then list[#list + 1] = { key = c, st = st } end
  end
  return list
end

-- all docks, any screen: their seqs number the next one
local function all_docks()
  local list = {}
  for _, c in ipairs(client.get()) do
    local st = c.valid and M.of(c)
    if st then list[#list + 1] = { key = c, st = st } end
  end
  return list
end

-- docks whose next placement takes their fraction of the workarea, not the size they
-- have: a new dock of a tiled client, another edge, another screen, a restart
local placed = setmetatable({}, { __mode = "k" })  -- dock -> the geometry its last pass gave it
local fresh = setmetatable({}, { __mode = "k" })
-- docks the next placement puts back at the size they were persisted with (restart)
local restored = setmetatable({}, { __mode = "k" })

-- Place every dock of screen s. Struts first go to zero (but a fullscreen / maximized
-- dock keeps its own), then each dock in order reads the workarea the earlier
-- ones left, takes its edge and sets its strut. A settled dock keeps its size in px
-- (a gutter change does not resize it); the stored fraction follows the geometry.
-- somewm's workarea is solved later, in its frame (#742): the pass starts from the
-- last solve's, the docks' reserves given back, and takes each placed dock itself.
local function pass(s, list)
  local sig = {}
  local extents = {}
  local free = compat.somewm and s.workarea or nil
  for _, d in ipairs(list) do
    local c = d.key
    if not dock.skips(c) then
      extents[c] = dock.extent(c:geometry(), d.st.edge, bw_of(c))
      local r = free and compat.client_reserve(c, s)
      if r then free = dock.grow(free, r.side, r.size) end
      c:struts(dock.struts())
    end
  end
  for _, d in ipairs(list) do
    local c, st = d.key, d.st
    if extents[c] then
      local bw = bw_of(c)
      local area = free or s.workarea
      local extent = extents[c]
      if fresh[c] then extent = dock.extent_of(st.fraction, st.edge, area)
      elseif restored[c] and st.extent then extent = st.extent end
      fresh[c], restored[c] = nil, nil
      local g = dock.geometry(st.edge, area, extent, bw)
      -- a terminal's cell steps would leave a gap between the dock and its strut
      c.size_hints_honor = false
      c:geometry(g)
      placed[c] = g
      local strut = dock.strut(st.edge, g, bw, s.geometry)
      local ext = dock.extent(g, st.edge, bw)
      compat.client_strut(c, st.edge, strut, ext)
      if free then free = dock.grow(free, st.edge, -ext) end
      sig[#sig + 1] = ("%s:%d,%d,%d,%d,%d"):format(tostring(compat.client_id(c)), g.x, g.y, g.width, g.height, strut)
      local fraction = dock.fraction(ext, st.edge, area)
      if math.abs(fraction - st.fraction) > 1e-3 or ext ~= st.extent then
        st.fraction, st.extent = fraction, ext
        set(c, st)
      end
    end
  end
  return table.concat(sig, ";")
end

-- A pass places the docks on the workarea as it reads it; placing a client can move the
-- gutter's or a bar's struts (whose signal is ours, ignored while settling), so passes
-- repeat until one changes nothing.
function M.settle(s)
  if settling or not (s and s.valid) then return end
  local list = dock.order(docks_on(s))
  if #list == 0 then return end
  settling = true
  local ok, err = pcall(function()
    local last
    for _ = 1, M.PASSES do
      local sig = pass(s, list)
      if sig == last then return end
      last = sig
    end
  end)
  settling = false
  if not ok then error(err, 0) end
end

-- Dock c to `edge`; the same edge again undocks. Returns the state, or nil when undocked.
function M.toggle(c, edge)
  local st = M.of(c)
  if st and st.edge == edge then M.undock(c); return nil end
  M.dock(c, edge)
  return M.of(c)
end

-- A floating client keeps its size across the new edge, a tiled one (or a dock moved to
-- another edge) takes `dock.size` (its stored fraction).
function M.dock(c, edge)
  if not dock.EDGES[edge] or dock.skips(c) then return end
  local prev = M.of(c)
  local st = { edge = edge, seq = prev and prev.seq or dock.next_seq(all_docks()),
               fraction = prev and prev.fraction or require("vimado.config").dock.size }
  fresh[c] = (prev or not c.floating) or nil
  ready[c] = true
  c.floating = true
  set(c, st)
  M.settle(c.screen)
end

function M.undock(c)
  if not M.of(c) then return end
  fresh[c], placed[c] = nil, nil
  set(c, nil)
  c.size_hints_honor = true
  compat.client_strut(c)
end

-- z H / L / K / J on a dock: the strut follows the geometry (settle reads it); false for
-- a client that is no dock, which the caller resizes as any
function M.resize(c, dir, n, step, min)
  local st = M.of(c)
  if not st then return false end
  if not dock.skips(c) then
    c:geometry(dock.resize(c:geometry(), st.edge, dir, n, step, min, bw_of(c)))
    M.settle(c.screen)
  end
  return true
end

local function on_manage(c)
  if not M.of(c) then return end
  -- awesome.restart() keeps the strut and floating, not the placement
  restored[c], c.floating, c.vimado_docked = true, true, true
  -- when this manage is over: its border and the rules' placement are in
  gears.timer.delayed_call(function()
    if not c.valid then return end
    ready[c] = true
    restored[c] = true
    M.settle(c.screen)
  end)
end

-- every screen's docks, on the next main loop turn once for a burst of changes
local queued = false
local seen = setmetatable({}, { __mode = "k" })  -- drawin -> the struts it signalled last
local function settle_all()
  if queued then return end
  queued = true
  gears.timer.delayed_call(function()
    queued = false
    for s in screen do M.settle(s) end
  end)
end

-- A mouse drop (#653, #669): with dock.snap a floating client dropped within awful.mouse.snap's distance
-- of an edge docks through vimado's dock. Never c.dockable: its strut is the client's
-- width alone and the gutter's strut swallows it (ADR 0028). The distance is awful's own,
-- so a drop that awful snapped flush to the edge is the one that docks.
local function snap_drop(c, geo)
  if c.valid and c.floating and not dock.skips(c) and c.screen then
    local s, st = c.screen, M.of(c)
    local act = dock.drop(st and st.edge, c:geometry(), placed[c], bw_of(c), { s.workarea, s.geometry },
      awful.mouse.snap.default_distance, require("vimado.config").dock.snap)
    if act == "undock" then M.undock(c)
    elseif act then M.dock(c, act)
    elseif st then M.settle(s) end  -- dropped back at its edge: flush again
  end
  return geo
end

local function connect()
  if connected then return end
  connected = true
  -- always: a dock dragged away undocks whatever dock.snap says (#669)
  awful.mouse.resize.add_leave_callback(snap_drop, "mouse.move")
  -- class-level: a screen RandR replaces needs nothing undone (ADR 0028)
  screen.connect_signal("property::workarea", function(s) M.settle(s) end)
  -- The dock's own strut hides a change of the gutter's or a bar's (struts combine by max
  -- from the screen edge), so the workarea does not signal it: the drawins' struts do.
  -- (a re-attach sets the same struts again: only a different value counts, or placing a
  -- client, which redraws the gutter, would ask for the next pass for ever)
  local drawins = rawget(_G, "drawin")
  if drawins and drawins.connect_signal then
    drawins.connect_signal("property::struts", function(d)
      local v = d:struts()
      local sig = ("%d,%d,%d,%d"):format(v.left, v.right, v.top, v.bottom)
      if seen[d] ~= sig then seen[d] = sig; settle_all() end
    end)
  end
  client.connect_signal(compat.signal("manage"), on_manage)
  client.connect_signal("property::screen", function(c)
    if M.of(c) then fresh[c] = true; M.settle(c.screen) end
  end)
  -- z f: a tiled client is no dock
  client.connect_signal("property::floating", function(c)
    if not c.floating and M.of(c) then M.undock(c) end
  end)
end

-- at startup, before clients are managed: the state survives awesome.restart()
function M.init()
  awful.client.property.persist(PROP, "string")
  connect()
end

return M
