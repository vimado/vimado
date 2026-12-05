-- vimado/widgets/sysmon.lua — cpu / mem / gpu / net aux side bar cells.
local awful = require("awful")
local gears = require("gears")
local GLib = require("lgi").GLib
local wibox = require("wibox")
local palette = require("vimado.palette")
local parse = require("vimado.widgets.parse")
local ink = require("vimado.ink")
local ui = require("vimado.ui")
local watchers = require("vimado.widgets.watchers")

local M = {}

-- A vertical cell's value has a fixed box (the column's width, its forced
-- height), so a new value only needs a repaint of that box. A textbox in
-- the bar emits layout_changed on every change, and awesome then lays the
-- whole aux bar out again (most of its idle CPU, #255): the bar holds this
-- proxy, which draws the textbox, instead. get_text and _private.layout
-- keep vimado_widget_tree's text and font.
local function fixed_value(tb, height)
  local w = wibox.widget.base.make_widget(nil, "vimado.sysmon.value")
  function w:fit(_, width) return width, height end
  function w:draw(ctx, cr, width, h) tb:draw(ctx, cr, width, h) end
  function w:get_text() return tb:get_text() end
  w._private.layout = tb._private.layout
  tb:connect_signal("widget::redraw_needed", function() w:emit_signal("widget::redraw_needed") end)
  return w
end

-- side bar cell (.side-widget): label over value, ink on paper; inline when
-- the aux bar runs horizontally (portrait). Returns widget, value textbox.
function M.cell(label, horizontal)
  local lbl = wibox.widget{
    markup = "<span foreground='"..palette.ink_3.."'>"..label:upper().."</span>",
    font = palette.fonts.mono_2xs, align = "center", widget = wibox.widget.textbox }
  local val = wibox.widget{ markup = "--", font = palette.fonts.mono_xs, align = "center",
    widget = wibox.widget.textbox }
  -- line-height 1 (8px label, 10px value) instead of Pango's taller lines
  if not horizontal then lbl.forced_height = palette.px(9) end
  local inner = horizontal
    and { lbl, val, spacing = 4, layout = wibox.layout.fixed.horizontal }
    or  { lbl, fixed_value(val, palette.px(11)), spacing = 1, layout = wibox.layout.fixed.vertical }
  local w = wibox.widget{
    { inner,
      top = horizontal and 0 or 5, bottom = horizontal and 0 or 5,
      left = horizontal and 8 or 0, right = horizontal and 8 or 0,
      widget = wibox.container.margin },
    -- 1px dashed ink_4 rule under (or right of) each cell
    bottom = horizontal and 0 or 1, right = horizontal and 1 or 0,
    color = ui.dash(palette.ink_4, horizontal), widget = wibox.container.margin }
  return w, val
end

local function show(val, s, alert)
  local col = alert and ink.current().color or palette.ink
  val.markup = "<span foreground='"..col.."'>"..s.."</span>"
end

-- A cell's run control, what the aux bar holds instead of its timer:
-- pause() while the bar is hidden, resume() (reads now) when it shows,
-- stop() for good when the bar rebuilds. `run` reads now and re-arms.
function M.control(timer, run)
  local c = { paused = false, dead = false }
  function c.pause()
    c.paused = true
    if timer.started then timer:stop() end
  end
  function c.resume()
    if c.dead or not c.paused then return end
    c.paused = false
    run()
  end
  function c.stop() c.pause(); c.dead = true end
  return c
end

-- a spawned command on a timer, reporting each run to vimado.widgets.watchers
-- (vimado_widgets_state). Same timer dance as awful.widget.watch (stop, spawn,
-- again), but 4.3's watch drops easy_async's error return: a command that
-- can't spawn never calls back, so report that error (the timer stays
-- stopped, as with watch). A paused or stopped cell doesn't re-arm when an
-- in-flight run returns. Returns control, watcher handle.
local function watch(name, command, interval, cb, w)
  local h = watchers.add{ name = name, bar = "sidebar", command = command, interval = interval }
  local timer = gears.timer{ timeout = interval }
  local c, inflight
  timer:connect_signal("timeout", function()
    if timer.started then timer:stop() end
    inflight = true
    local pid = awful.spawn.easy_async(command, function(out, err, reason, code)
      inflight = false
      h:report(out, err, reason, code)
      cb(w, out)
      if not c.paused then timer:again() end
    end)
    if type(pid) == "string" then
      inflight = false
      h:report(nil, "spawn: " .. pid, "spawn", nil)
    end
  end)
  -- an in-flight run re-arms on return
  c = M.control(timer, function() if not inflight then timer:emit_signal("timeout") end end)
  timer:emit_signal("timeout")
  return c, h
end

local function slurp(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

-- in-process cells (cpu, mem, net) read /proc on one shared timer per
-- interval instead of spawning: no fork, and their value changes land in
-- the same main-loop pass, so the aux bar redraws once per tick, not once
-- per cell. The timer runs while any cell listens.
local clocks = {}  -- interval -> { timer, fns = { fn = true } }
local function listen(interval, fn, on)
  local k = clocks[interval]
  if not k then
    k = { fns = {} }
    k.timer = gears.timer{ timeout = interval, callback = function()
      for f in pairs(k.fns) do f() end
    end }
    clocks[interval] = k
  end
  k.fns[fn] = on or nil
  if next(k.fns) and not k.timer.started then k.timer:start()
  elseif not next(k.fns) and k.timer.started then k.timer:stop() end
end

-- `read()` -> report text, error | nil: reads now and paints, every
-- `interval` s. Returns control, watcher handle.
local function poll(name, what, interval, read)
  local h = watchers.add{ name = name, bar = "sidebar", command = what, interval = interval }
  local function tick() h:report(read()) end
  local c = { paused = false, dead = false }
  function c.pause() c.paused = true; listen(interval, tick, false) end
  function c.resume()
    if c.dead or not c.paused then return end
    c.paused = false
    tick()
    listen(interval, tick, true)
  end
  function c.stop() c.pause(); c.dead = true end
  tick()
  listen(interval, tick, true)
  return c, h
end

-- values are compact (no units) to fit the 32px column, like the mockup.
-- each returns widget, control (M.control), watcher (the aux bar pauses
-- cells while hidden, stops them and removes watchers when it rebuilds)
function M.cpu(horizontal)
  local w, val = M.cell("cpu", horizontal)
  local prev
  local c, h = poll("cpu", "read /proc/stat", 2, function()
    local stat = slurp("/proc/stat")
    if not stat then return nil, "can't read /proc/stat" end
    local first = stat:match("[^\n]+") or ""
    local cur = parse.cpu_times(first)
    local pct = parse.cpu_pct(prev, cur); prev = cur
    if pct then show(val, pct) end
    return first
  end)
  return w, c, h
end

function M.mem(horizontal)
  local w, val = M.cell("mem", horizontal)
  local c, h = poll("mem", "read /proc/meminfo", 2, function()
    local pct = parse.meminfo_pct(slurp("/proc/meminfo") or "")
    if not pct then return nil, "can't read /proc/meminfo" end
    show(val, pct, pct > 70)
    return tostring(pct)
  end)
  return w, c, h
end

function M.gpu(horizontal)
  local w, val = M.cell("gpu", horizontal)
  -- spawned as argv, no shell: a redirect would reach nvidia-smi as an
  -- argument; stderr lands in the watcher's error instead
  local c, h = watch("gpu",
    "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits",
    3, function(_, out)
      local g = parse.gpu(out or "")
      if g then show(val, g, g > 80) else show(val, "--") end
    end, w)
  return w, c, h
end

-- the default route's tx rate since the last tick
function M.net(horizontal)
  local w, val = M.cell("net", horizontal)
  local prev
  local c, h = poll("net", "read /proc/net/route /proc/net/dev", 2, function()
    local iface = parse.default_iface(slurp("/proc/net/route") or "")
    local _, tx = parse.net_bytes(iface and slurp("/proc/net/dev") or "", iface)
    local t = GLib.get_monotonic_time() / 1e6
    if not tx then
      show(val, "--")
    elseif prev and prev.iface == iface then
      show(val, parse.rate_int((tx - prev.tx) / math.max(t - prev.t, 0.001)))
    end
    prev = tx and { iface = iface, tx = tx, t = t } or nil
    return ("iface %s tx %s"):format(iface or "--", tx or "--")
  end)
  return w, c, h
end

-- reads vimado.widgets.battery's poller (start it first; no battery, no
-- cell). "+87" while charging. Returns widget, undo.
function M.battery(horizontal)
  local battery = require("vimado.widgets.battery")
  local w, val = M.cell("bat", horizontal)
  local function paint(b) show(val, (b.charging and "+" or "") .. b.pct, b.level ~= "ok") end
  if battery.state() then paint(battery.state()) end
  awesome.connect_signal("vimado::battery", paint)
  return w, function() awesome.disconnect_signal("vimado::battery", paint) end
end

return M
