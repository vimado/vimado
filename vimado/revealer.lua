-- vimado/revealer.lua — the bars' reveal rules at runtime (vimado/reveal.lua).
-- While a modal mode holds (vimado::modal) every screen's wibar and gutter rise
-- above a fullscreen client (#328; off with modal.reveal = false): only
-- `ontop` changes, a hidden gutter stays hidden, focus and fullscreen stay.
-- In zen mode (#331, vimado/zenmode.lua) a screen's bars are hidden instead,
-- and a mode or a hover on the 2px edge strip at a bar's side shows them
-- over the clients (no struts: the clients keep the room) until it ends.
local gears = require("gears")
local wibox = require("wibox")
local compat = require("vimado.compat")
local config = require("vimado.config")
local palette = require("vimado.palette")
local reveal = require("vimado.reveal")
local zenmode = require("vimado.zenmode")

local M = {}

local st = reveal.new()
local saved = setmetatable({}, { __mode = "k" })   -- bar -> its own ontop while raised
local zeroed = setmetatable({}, { __mode = "k" })  -- bar -> its struts are held at 0 (zen)
local guarded = setmetatable({}, { __mode = "k" })
local queued = false
local wired = false

-- whether a client fills s (reveal.raise: only those raise a bar on somewm)
local function fullscreen(s)
  for _, c in ipairs(s.clients) do
    if c.fullscreen then return true end
  end
  return false
end

local function raise_modal() return type(config.modal) == "table" and config.modal.reveal == true end

-- a screen's bars and their own visibility (the gutter's Zb)
local function bars(s)
  local out = {}
  if s.mywibar then out[#out + 1] = { name = "wibar", bar = s.mywibar, own = true } end
  if s.mygutter then
    out[#out + 1] = { name = "gutter", bar = s.mygutter, own = not require("vimado.wibar").show_all }
  end
  return out
end

local function clear(bar)
  local sv = bar:struts()
  if (sv.left or 0) + (sv.right or 0) + (sv.top or 0) + (sv.bottom or 0) > 0 then
    bar:struts{ left = 0, right = 0, top = 0, bottom = 0 }
  end
end

-- awful.wibar re-attaches (and sets its struts) on a visibility or position
-- change, the gutter's resize included: keep them at 0 while zen holds
local function guard(bar)
  if guarded[bar] then return end
  guarded[bar] = true
  bar:connect_signal("property::struts", function() if zeroed[bar] then clear(bar) end end)
end

local watch

-- the hover strip along a hidden bar's side; shown while zen hides the bar
local function edge(s, name, bar, show)
  s.vimado_zen_edges = s.vimado_zen_edges or {}
  local e = s.vimado_zen_edges[name]
  if not show then
    if e then e.visible = false end
    return
  end
  if not e then
    e = wibox{ screen = s, ontop = true, visible = false, bg = palette.role.border_subtle }
    e:set_widget(wibox.widget.textbox())  -- an empty wibox gets no pointer events
    e:connect_signal("mouse::enter", function()
      if not s.valid then return end
      M.hold("edge", s.index)
      watch:again()
    end)
    s.vimado_zen_edges[name] = e
  end
  e:geometry(reveal.edge(s.geometry, bar.position, palette.dpx(2)))
  e.visible = true
end

local function apply()
  queued = false
  local raise = raise_modal()
  for s in screen do
    local zen = zenmode.on(s)
    if not zen then reveal.release(st, "edge", s.index) end
    local shown = reveal.revealed(st, s.index, zen, raise)
    local full = compat.somewm and fullscreen(s)
    for _, b in ipairs(bars(s)) do
      local bar = b.bar
      local visible, up, struts = reveal.look(zen, shown, b.own)
      up = reveal.raise(up, struts, compat.somewm, full)
      local ontop
      ontop, saved[bar] = reveal.bar(up, saved[bar], bar.ontop)
      if bar.ontop ~= ontop then bar.ontop = ontop end
      guard(bar)
      local was = zeroed[bar]
      zeroed[bar] = (not struts) or nil  -- before visible: its re-attach sets the struts
      local flipped = bar.visible ~= visible
      if flipped then bar.visible = visible end
      if not struts then
        clear(bar)
      elseif was and bar.visible and not flipped then
        bar.position = bar.position  -- re-attach: the struts come back
      end
      edge(s, b.name, bar, zen and b.own and not shown)
    end
  end
end

-- an exit + enter pair (normal -> visual, the palette's query modes) lands
-- as one restack, after both signals
local function queue()
  if queued then return end
  queued = true
  gears.timer.delayed_call(apply)
end

-- reason: "modal", or "edge" for one screen (sid)
function M.hold(reason, sid) reveal.hold(st, reason, sid); queue() end
function M.release(reason, sid) reveal.release(st, reason, sid); queue() end

-- an edge reveal lasts while the pointer is over that screen's bars or edges
local function check()
  local sids = reveal.screens(st, "edge")
  if #sids == 0 then return watch:stop() end
  local m = mouse.coords()
  for _, sid in ipairs(sids) do
    local s = screen[sid]
    local rects = {}
    if s and s.valid then
      for _, b in ipairs(bars(s)) do
        if b.bar.visible then rects[#rects + 1] = b.bar:geometry() end
      end
    end
    if not reveal.inside(rects, m.x, m.y) then M.release("edge", sid) end
  end
end

function M.setup()
  if wired then return end
  wired = true
  watch = gears.timer{ timeout = 0.3, callback = check }
  awesome.connect_signal("vimado::modal", function(event)
    if event == "exit" then M.release("modal") else M.hold("modal") end
  end)
  awesome.connect_signal("vimado::zen", queue)
  awesome.connect_signal("manga::aux_toggled", queue)
  -- the gutter is rebuilt (a new bar) when the geometry crosses a breakpoint
  screen.connect_signal("property::geometry", queue)
  -- somewm raises a bar only over a fullscreen client (reveal.raise)
  if compat.somewm then client.connect_signal("property::fullscreen", queue) end
  queue()
end

return M
