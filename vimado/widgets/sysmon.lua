-- vimado/widgets/sysmon.lua — cpu / mem / gpu / net gutter cells.
local awful = require("awful")
local gears = require("gears")
local GLib = require("lgi").GLib
local wibox = require("wibox")
local palette = require("vimado.palette")
local parse = require("vimado.widgets.parse")
local ink = require("vimado.ink")
local ui = require("vimado.ui")
local watchers = require("vimado.widgets.watchers")
local fold = require("vimado.fold")

local M = {}

-- A vertical cell's value has a fixed box (the column's width, its forced
-- height), so a new value only needs a repaint of that box. A textbox in
-- the bar emits layout_changed on every change, and awesome then lays the
-- whole gutter out again (most of its idle CPU, #255): the bar holds this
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

-- A folded cell (#326) sits beside another, so its box is its text's width:
-- it lays the gutter out again only when that width changes, not on every
-- new value (a fixed half of the column clips "n27K").
local function natural_value(tb, height)
  local w = wibox.widget.base.make_widget(nil, "vimado.sysmon.folded")
  local ctx, last
  local function measure(c) return (wibox.widget.base.fit_widget(w, c, tb, math.huge, height)) end
  function w:fit(c)
    ctx = c
    last = measure(c)
    return last, height
  end
  function w:draw(c, cr, width, h) tb:draw(c, cr, width, h) end
  function w:get_text() return tb:get_text() end
  w._private.layout = tb._private.layout
  tb:connect_signal("widget::redraw_needed", function() w:emit_signal("widget::redraw_needed") end)
  tb:connect_signal("widget::layout_changed", function()
    if not ctx or measure(ctx) ~= last then w:emit_signal("widget::layout_changed") end
  end)
  return w
end

-- side bar cell (.side-widget): label over value, ink on paper; inline when
-- the gutter runs horizontally (portrait). Folded (#326, .wm-aux-sys.is-folded):
-- one textbox, the label's lower-case letter then the value, half the column
-- wide. Returns widget, cell: cell.show(text, alert) paints the value (an
-- unchanged one is skipped), cell.fold(folded) re-lays the cell out.
function M.cell(label, horizontal)
  local lbl = wibox.widget{ font = palette.fonts.mono_2xs, align = "center", widget = wibox.widget.textbox }
  local val = wibox.widget{ markup = "--", font = palette.fonts.mono_xs, align = "center",
    widget = wibox.widget.textbox }
  -- line-height 1 (8px label, 10px value) instead of Pango's taller lines
  if not horizontal then lbl.forced_height = palette.px(9) end
  local open_inner = horizontal
    and wibox.widget{ lbl, val, spacing = 4, layout = wibox.layout.fixed.horizontal }
    or  wibox.widget{ lbl, fixed_value(val, palette.px(11)), spacing = 1, layout = wibox.layout.fixed.vertical }
  local both = wibox.widget{ font = palette.fonts.mono_2xs, align = "center", ellipsize = "none",
    widget = wibox.widget.textbox }
  local folded_inner = horizontal and both or natural_value(both, palette.px(9))
  local pad = wibox.widget{ open_inner, widget = wibox.container.margin }
  local w = wibox.widget{ pad,
    -- 1px dashed ink_4 rule under (or right of) each cell
    bottom = horizontal and 0 or 1, right = horizontal and 1 or 0,
    color = ui.dash(palette.ink_4, horizontal), widget = wibox.container.margin }

  local c = { folded = false, text = "--", alert = false }
  local function paint()
    local col = c.alert and ink.current().color or palette.ink
    if c.folded then
      -- alerts colour the value only, never the letter
      -- the letter hugs its value: "n23K" (16px at 8px) must fit half the 32px column
      both.markup = "<span letter_spacing='-1024' foreground='"..palette.ink_3.."'>"
        ..fold.label(label, true).."</span><span letter_spacing='-320' foreground='"..col.."'>"..fold.short(c.text).."</span>"
    else
      val.markup = "<span foreground='"..col.."'>"..c.text.."</span>"
    end
  end
  function c.show(text, alert)
    text, alert = tostring(text), alert == true
    if text == c.text and alert == c.alert then return end
    c.text, c.alert = text, alert
    paint()
  end
  function c.fold(folded)
    c.folded = folded
    lbl.markup = "<span foreground='"..palette.ink_3.."'>"..fold.label(label, false).."</span>"
    pad.widget = folded and folded_inner or open_inner
    if horizontal then
      pad.top, pad.bottom, pad.left, pad.right = 0, 0, folded and 4 or 8, folded and 4 or 8
    else
      pad.top, pad.bottom, pad.left, pad.right = folded and 3 or 5, folded and 3 or 5, 0, 0
    end
    paint()
  end
  c.fold(false)
  return w, c
end

local function show(cell, s, alert) cell.show(s, alert) end

-- A cell's run control, what the gutter holds instead of its timer:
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
  -- a running timer takes a new timeout only when re-armed
  function c.set_interval(n)
    timer.timeout = n
    if timer.started then timer:again() end
  end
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
-- the same main-loop pass, so the gutter redraws once per tick, not once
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
  -- moves to the shared clock of the new interval
  function c.set_interval(n)
    if n == interval then return end
    listen(interval, tick, false)
    interval = n
    if not c.paused then listen(interval, tick, true) end
  end
  tick()
  listen(interval, tick, true)
  return c, h
end

-- c.fold(folded): the cell's look and its poll interval (vimado/fold.lua, #326)
local function foldable(c, cell, h, base)
  function c.fold(folded)
    cell.fold(folded)
    local n = fold.interval(base, folded)
    c.set_interval(n)
    h:set("interval", n)
  end
  return c
end
M.foldable = foldable

-- values are compact (no units) to fit the 32px column, like the mockup.
-- each returns widget, control (M.control), watcher (the gutter pauses
-- cells while hidden, stops them and removes watchers when it rebuilds)
function M.cpu(horizontal)
  local w, cell = M.cell("cpu", horizontal)
  local prev
  local c, h = poll("cpu", "read /proc/stat", 2, function()
    local stat = slurp("/proc/stat")
    if not stat then return nil, "can't read /proc/stat" end
    local first = stat:match("[^\n]+") or ""
    local cur = parse.cpu_times(first)
    local pct = parse.cpu_pct(prev, cur); prev = cur
    if pct then show(cell, pct) end
    return first
  end)
  return w, foldable(c, cell, h, 2), h
end

function M.mem(horizontal)
  local w, cell = M.cell("mem", horizontal)
  local c, h = poll("mem", "read /proc/meminfo", 2, function()
    local pct = parse.meminfo_pct(slurp("/proc/meminfo") or "")
    if not pct then return nil, "can't read /proc/meminfo" end
    show(cell, pct, pct > 70)
    return tostring(pct)
  end)
  return w, foldable(c, cell, h, 2), h
end

function M.gpu(horizontal)
  local w, cell = M.cell("gpu", horizontal)
  -- spawned as argv, no shell: a redirect would reach nvidia-smi as an
  -- argument; stderr lands in the watcher's error instead
  local c, h = watch("gpu",
    "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits",
    3, function(_, out)
      local g = parse.gpu(out or "")
      if g then show(cell, g, g > 80) else show(cell, "--") end
    end, w)
  return w, foldable(c, cell, h, 3), h
end

-- the default route's tx rate since the last tick
function M.net(horizontal)
  local w, cell = M.cell("net", horizontal)
  local prev
  local c, h = poll("net", "read /proc/net/route /proc/net/dev", 2, function()
    local iface = parse.default_iface(slurp("/proc/net/route") or "")
    local _, tx = parse.net_bytes(iface and slurp("/proc/net/dev") or "", iface)
    local t = GLib.get_monotonic_time() / 1e6
    if not tx then
      show(cell, "--")
    elseif prev and prev.iface == iface then
      show(cell, parse.rate_int((tx - prev.tx) / math.max(t - prev.t, 0.001)))
    end
    prev = tx and { iface = iface, tx = tx, t = t } or nil
    return ("iface %s tx %s"):format(iface or "--", tx or "--")
  end)
  return w, foldable(c, cell, h, 2), h
end

-- reads vimado.widgets.battery's poller (start it first; no battery, no
-- cell). "+87" while charging. Returns widget, undo, cell (cell.fold: the
-- battery poller also drives the toasts, so folding keeps its pace).
function M.battery(horizontal)
  local battery = require("vimado.widgets.battery")
  local w, cell = M.cell("bat", horizontal)
  local function paint(b) show(cell, (b.charging and "+" or "") .. b.pct, b.level ~= "ok") end
  if battery.state() then paint(battery.state()) end
  awesome.connect_signal("vimado::battery", paint)
  return w, function() awesome.disconnect_signal("vimado::battery", paint) end, cell
end

return M
