-- vimado/widgets/sysmon.lua — cpu / mem / gpu / net aux side bar cells.
local awful = require("awful")
local wibox = require("wibox")
local palette = require("vimado.palette")
local parse = require("vimado.widgets.parse")
local ink = require("vimado.ink")
local ui = require("vimado.ui")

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
    local k = palette.metrics.chrome_scale
    lbl.forced_height, val.forced_height = math.floor(9 * k + 0.5), math.floor(11 * k + 0.5)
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

-- values are compact (no units) to fit the 32px column, like the mockup.
-- each returns widget, timer (the aux bar stops timers when it rebuilds)
function M.cpu(horizontal)
  local w, val = M.cell("cpu", horizontal)
  local prev
  local _, timer = awful.widget.watch("cat /proc/stat", 2, function(_, out)
    local first = out:match("[^\n]+") or ""
    local cur = parse.cpu_times(first)
    local pct = parse.cpu_pct(prev, cur); prev = cur
    if pct then show(val, pct) end
  end, w)
  return w, timer
end

function M.mem(horizontal)
  local w, val = M.cell("mem", horizontal)
  local _, timer = awful.widget.watch("free -m", 3, function(_, out)
    local m = parse.mem(out)
    if m then show(val, m.pct, m.pct > 70) end
  end, w)
  return w, timer
end

function M.gpu(horizontal)
  local w, val = M.cell("gpu", horizontal)
  local _, timer = awful.widget.watch(
    "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null",
    3, function(_, out)
      local g = parse.gpu(out or "")
      if g then show(val, g, g > 80) else show(val, "--") end
    end, w)
  return w, timer
end

function M.net(horizontal)
  local w, val = M.cell("net", horizontal)
  local _, timer = awful.widget.watch({ root .. "bin/net-rate.sh" }, 2, function(_, out)
    show(val, ((out or "--"):gsub("%s+$", "")))
  end, w)
  return w, timer
end

return M
