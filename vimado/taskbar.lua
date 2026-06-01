-- vimado/taskbar.lua — vimado bottom bar.
local awful = require("awful")
local wibox = require("wibox")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local layouts = require("vimado.layouts")
local mpd = require("vimado.widgets.mpd")
local volume = require("vimado.widgets.volume")

local T = {}

local function seg(label, dark)
  local lbl = wibox.widget{
    markup = "<span foreground='"..palette.ink_3.."'>"..label.."</span>",
    font = palette.fonts.mono_sm, widget = wibox.widget.textbox }
  local val = wibox.widget{ markup = "", font = palette.fonts.mono, widget = wibox.widget.textbox }
  local bg = wibox.widget{
    { { lbl, val, spacing = 6, layout = wibox.layout.fixed.horizontal },
      left = 10, right = 10, widget = wibox.container.margin },
    bg = dark and palette.ink or palette.paper,
    fg = dark and palette.paper or palette.ink,
    widget = wibox.container.background }
  return bg, val
end

function T.setup(s)
  s.mytaskbar = awful.wibar{ position = "bottom", screen = s,
    height = palette.metrics.taskbar_height, bg = palette.paper, fg = palette.ink }

  local tagseg, tagval = seg("tag", true)
  local layseg, layval = seg("layout", false)
  local focseg, focval = seg("focus", false)

  local function refresh()
    local t = s.selected_tag
    tagval.markup = "<span foreground='"..palette.paper.."'>"..
      (t and (t.index .. "·" .. t.name) or "—") .. "</span>"
    local l = awful.layout.get(s)
    layval.text = layouts.glyph(l) .. " " .. layouts.label(l)
    local c = client.focus
    focval.text = c and ((c.class or c.name or "—"):lower()) or "—"
  end
  s:connect_signal("tag::history::update", refresh)
  client.connect_signal("focus", refresh)
  client.connect_signal("unfocus", refresh)
  tag.connect_signal("property::layout", refresh)
  refresh()

  local volw = volume()
  local nptext = mpd(48)
  local npbg = wibox.widget{
    { { { markup = "▶", font = palette.fonts.mono, widget = wibox.widget.textbox },
        nptext, spacing = 8, layout = wibox.layout.fixed.horizontal },
      left = 12, right = 12, widget = wibox.container.margin },
    bg = ink.current().color, fg = palette.paper,
    widget = wibox.container.background }
  ink.subscribe(function(st) npbg.bg = st.color end)

  s.mytaskbar:setup{
    layout = wibox.layout.align.horizontal,
    { tagseg, layseg, focseg, spacing = 0, layout = wibox.layout.fixed.horizontal },
    nil,
    { volw, npbg, spacing = 0, layout = wibox.layout.fixed.horizontal },
  }
  return s.mytaskbar
end

return T
