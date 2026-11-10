-- vimado/widgets/sysmon.lua — cpu / mem / gpu / net aux side bar cells.
local awful = require("awful")
local gears = require("gears")
local wibox = require("wibox")
local palette = require("vimado.palette")
local parse = require("vimado.widgets.parse")
local ink = require("vimado.ink")
local ui = require("vimado.ui")
local watchers = require("vimado.widgets.watchers")

local M = {}
local root = require("vimado.config").root

-- side bar cell (.side-widget): label over value, ink on paper; inline when
-- the aux bar runs horizontally (portrait). Returns widget, value textbox.
function M.cell(label, horizontal)
  local lbl = wibox.widget{
    markup = "<span foreground='"..palette.ink_3.."'>"..label:upper().."</span>",
    font = palette.fonts.mono_2xs, align = "center", widget = wibox.widget.textbox }
  local val = wibox.widget{ markup = "--", font = palette.fonts.mono_xs, align = "center",
    widget = wibox.widget.textbox }
  -- line-height 1 (8px label, 10px value) instead of Pango's taller lines
  if not horizontal then
    lbl.forced_height, val.forced_height = palette.px(9), palette.px(11)
  end
  local inner = horizontal
    and { lbl, val, spacing = 4, layout = wibox.layout.fixed.horizontal }
    or  { lbl, val, spacing = 1, layout = wibox.layout.fixed.vertical }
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

-- awful.widget.watch, reporting each run to vimado.widgets.watchers
-- (vimado_widgets_state). Same timer dance (stop, spawn, again), but 4.3's
-- watch drops easy_async's error return: a command that can't spawn never
-- calls back, so report that error (the timer stays stopped, as with watch).
-- Returns timer, watcher handle.
local function watch(name, command, interval, cb, w)
  local h = watchers.add{ name = name, bar = "sidebar", command = command, interval = interval }
  local timer = gears.timer{ timeout = interval }
  timer:connect_signal("timeout", function()
    timer:stop()
    local pid = awful.spawn.easy_async(command, function(out, err, reason, code)
      h:report(out, err, reason, code)
      cb(w, out)
      timer:again()
    end)
    if type(pid) == "string" then h:report(nil, "spawn: " .. pid, "spawn", nil) end
  end)
  timer:start()
  timer:emit_signal("timeout")
  return timer, h
end

-- values are compact (no units) to fit the 32px column, like the mockup.
-- each returns widget, timer, watcher (the aux bar stops timers and removes
-- watchers when it rebuilds)
function M.cpu(horizontal)
  local w, val = M.cell("cpu", horizontal)
  local prev
  local timer, h = watch("cpu", "cat /proc/stat", 2, function(_, out)
    local first = out:match("[^\n]+") or ""
    local cur = parse.cpu_times(first)
    local pct = parse.cpu_pct(prev, cur); prev = cur
    if pct then show(val, pct) end
  end, w)
  return w, timer, h
end

function M.mem(horizontal)
  local w, val = M.cell("mem", horizontal)
  local timer, h = watch("mem", "free -m", 3, function(_, out)
    local m = parse.mem(out)
    if m then show(val, m.pct, m.pct > 70) end
  end, w)
  return w, timer, h
end

function M.gpu(horizontal)
  local w, val = M.cell("gpu", horizontal)
  -- spawned as argv, no shell: a redirect would reach nvidia-smi as an
  -- argument; stderr lands in the watcher's error instead
  local timer, h = watch("gpu",
    "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits",
    3, function(_, out)
      local g = parse.gpu(out or "")
      if g then show(val, g, g > 80) else show(val, "--") end
    end, w)
  return w, timer, h
end

function M.net(horizontal)
  local w, val = M.cell("net", horizontal)
  local timer, h = watch("net", { root .. "bin/net-rate.sh" }, 2, function(_, out)
    show(val, ((out or "--"):gsub("%s+$", "")))
  end, w)
  return w, timer, h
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
