-- vimado/widgets/sysmon.lua — cpu / mem / gpu / net wibar cells.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local parse = require("vimado.widgets.parse")

local M = {}
local config_dir = gears.filesystem.get_configuration_dir()

local function cell(label)
  local lbl = wibox.widget{
    markup = "<span foreground='"..palette.ink_4.."'>"..label.."</span>",
    font = palette.fonts.mono_sm, widget = wibox.widget.textbox }
  local val = wibox.widget{ markup = "--", font = palette.fonts.mono, widget = wibox.widget.textbox }
  local w = wibox.widget{
    { { lbl, val, spacing = 4, layout = wibox.layout.fixed.horizontal },
      left = 6, right = 6, widget = wibox.container.margin },
    widget = wibox.container.background }
  return w, val
end

local function paper(s) return "<span foreground='"..palette.paper.."'>"..s.."</span>" end

function M.cpu()
  local w, val = cell("cpu")
  local prev
  awful.widget.watch("cat /proc/stat", 2, function(_, out)
    local first = out:match("[^\n]+") or ""
    local cur = parse.cpu_times(first)
    local pct = parse.cpu_pct(prev, cur); prev = cur
    if pct then val.markup = paper(pct.."%") end
  end, w)
  return w
end

function M.mem()
  local w, val = cell("mem")
  awful.widget.watch("free -m", 3, function(_, out)
    local m = parse.mem(out)
    if m then
      local col = m.pct > 70 and palette.ansi.red or palette.paper
      val.markup = "<span foreground='"..col.."'>"..m.used.."G/"..m.total.."G</span>"
    end
  end, w)
  return w
end

function M.gpu()
  local w, val = cell("gpu")
  awful.widget.watch(
    "nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null",
    3, function(_, out)
      local g = parse.gpu(out or "")
      if g then
        local col = g > 80 and palette.ansi.red or palette.paper
        val.markup = "<span foreground='"..col.."'>"..g.."%</span>"
      else
        val.markup = "--"
      end
    end, w)
  return w
end

function M.net()
  local w, val = cell("net")
  awful.widget.watch(config_dir .. "bin/net-rate.sh", 2, function(_, out)
    val.markup = paper((out or "--"):gsub("%s+$", ""))
  end, w)
  return w
end

return M
