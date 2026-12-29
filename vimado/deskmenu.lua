-- vimado/deskmenu.lua — right-click desktop menu (mockup app.jsx context menu,
-- colors_and_type.css .mt-menu.context). Entries come from vimado.menus.
local awful = require("awful")
local compat = require("vimado.compat")
local draw = require("vimado.draw")
local lineicon = require("vimado.lineicon")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local menus = require("vimado.menus")
local layouts = require("vimado.layouts")
local launcher = require("vimado.launcher")
local cmdpalette = require("vimado.cmdpalette")
local power = require("vimado.power")
local ui = require("vimado.ui")

local M = {}
local popup, grabber

local NOTCH = palette.px(9)  -- room above the frame for the speech-bubble notch (::before)

local actions = {
  launcher = function() launcher.open() end,
  palette  = function() cmdpalette.open() end,
  layout   = function() awful.layout.inc(1) end,
  gutter   = function() require("vimado.modes.cmd").gutter() end,
  restart  = function() awesome.restart() end,
  config   = function() require("vimado.modes.cmd").open_config() end,
  daynight = function() require("vimado.daynightsync").toggle() end,
  osk      = function() require("vimado.oskbar").toggle() end,
  tag      = function(i) require("vimado.modes.cmd").view_tag(i) end,
  power    = function() power.open() end,
  spawn    = function(cmd) require("vimado.spawn").run(cmd) end,
  -- the lesson runs nested; the script's missing-program line is all that shows
  tutor    = function(cmd)
    local failed = require("vimado.spawn").failed
    local pid = awful.spawn.with_line_callback(cmd, { stderr = function(l)
      if l:find("^vimado%-tutor needs") then failed(l) end
    end })
    if type(pid) ~= "number" then failed(pid) end
  end,
  -- the palette's rows alone: it closed, and ended the mode, before this
  close    = function() M.hide() end,
  menu     = function() M.show() end,
}

function M.hide()
  if grabber then awful.keygrabber.stop(grabber); grabber = nil end
  if popup then popup.visible = false; popup = nil end
end

-- headings, icons and line numbers: nahui fg-2, as fg-3 is 2.5:1 on surface-4
-- in nahui-midnight
local function quiet()
  return palette.skin == "nahui" and palette.role.fg_2 or palette.role.fg_3
end

local function section(text)
  return wibox.widget{
    { markup = "<span letter_spacing='1400' foreground='" .. quiet() .. "'>"
        .. ui.esc(text:upper()) .. "</span>",
      font = palette.fonts.mono_xs, widget = wibox.widget.textbox },
    left = palette.px(12), right = palette.px(12), top = palette.px(6), bottom = palette.px(2), widget = wibox.container.margin,
  }
end

-- the menu's ground: manga's paper, nahui's raised surface-4
local function ground()
  return palette.skin == "nahui" and palette.role.surface_4 or palette.role.bg
end

-- 1px rule with 5px above/below (.menu-sep), `span` wide: manga's dashed
-- ink_4, nahui's solid hairline on surface-4
local function sep(span)
  if palette.skin == "nahui" then
    local role = palette.role  -- border_raised is derived in palette.apply, not a token
    return draw.rule{ color = role.border_raised, line = 1, height = palette.px(11), span = span }
  end
  return draw.rule{ color = palette.role.border_subtle, line = 1, height = palette.px(11),
    dash = { 3, 3 }, offset = 1, span = span }
end

local function row(it, prefix, accent)
  local base = it.danger and palette.role.danger or palette.role.fg_1
  local normal = { bg = ground(), fg = base }
  local hot = { bg = it.danger and palette.role.danger or palette.role.menu_active_bg, fg = it.danger and palette.role.accent_fg or palette.role.menu_active_fg }
  -- nahui: the row's line pictogram (#487) in the prefix slot, recoloured on hover
  local icon = palette.skin == "nahui" and it.icon and lineicon.new(it.icon, quiet(), palette.px(14)) or nil
  local pre = icon and wibox.widget{ icon, forced_width = palette.px(14), valign = "center", widget = wibox.container.place }
    or wibox.widget{ forced_width = palette.px(14), font = palette.fonts.mono, widget = wibox.widget.textbox }
  local function paint_prefix(h)
    local c = it.danger and (h and palette.role.accent_fg or palette.role.danger) or (h and accent or quiet())
    if icon then icon.color = c; return end
    pre.markup = "<span foreground='" .. c .. "'>" .. ui.esc(prefix or "") .. "</span>"
  end
  local keys = wibox.widget{ spacing = palette.px(2), layout = wibox.layout.fixed.horizontal }
  for _, k in ipairs(it.keys or {}) do keys:add(ui.kbd(k)) end
  local left = wibox.widget{ pre, { text = it.label, font = palette.fonts.mono, widget = wibox.widget.textbox },
    spacing = palette.px(10), layout = wibox.layout.fixed.horizontal }
  local right = wibox.widget{ keys, left = palette.px(16), widget = wibox.container.margin }
  local bgw = wibox.widget{
    {
      {
        left,
        nil,
        right,
        layout = wibox.layout.align.horizontal,
      },
      left = palette.px(12), right = palette.px(12), top = palette.px(4), bottom = palette.px(4), widget = wibox.container.margin,
    },
    widget = wibox.container.background,
  }
  ui.hover(bgw, normal, hot, paint_prefix)
  bgw:buttons(gears.table.join(awful.button({}, 1, function()
    M.hide()
    actions[it.action](it.arg)
  end)))
  return bgw, { left, right }
end

-- speech-bubble notch: a 10px paper square turned 45deg on the frame's top
-- edge, 22px in, with ink on its two upper sides; stacked over the border
local function with_notch(child)
  local notch = draw.canvas{ name = "vimado.deskmenu.notch",
    size = function() return palette.px(40), NOTCH + palette.px(8) end,
    paint = function(_, cr)
      cr:translate(palette.px(27), NOTCH - palette.px(2))
      cr:scale(palette.metrics.chrome_scale, palette.metrics.chrome_scale)
      cr:rotate(math.pi / 4)
      cr:rectangle(-5, -5, 10, 10)
      cr:set_source(gears.color(palette.role.bg))
      cr:fill()
      cr:move_to(-5, 5); cr:line_to(-5, -5); cr:line_to(5, -5)
      cr:set_source(gears.color(palette.role.border_default))
      cr:set_line_width(2)
      cr:stroke()
    end }
  return wibox.widget{
    { child, top = NOTCH, widget = wibox.container.margin },
    { notch, halign = "left", valign = "top", widget = wibox.container.place },
    layout = wibox.layout.stack,
  }
end

-- align rows claim whatever width fit() offers, so size the menu from the
-- widest row's natural parts: 12+12 row margins, 2+2 border, 2 shadow
local function natural_width(parts, ctx)
  local fit = function(w) return (compat.fit(ctx, w, math.huge, math.huge)) end
  local widest = 0
  for _, p in ipairs(parts) do widest = math.max(widest, fit(p[1]) + fit(p[2])) end
  -- nahui: 240px (Menu/README.md) is a floor, not a cap: a fixed width cut the keycaps of long chords
  if palette.skin == "nahui" then return math.max(palette.px(240), widest + palette.px(24)) + palette.px(2) end
  return math.max(palette.px(220), widest + palette.px(24)) + palette.px(4) + palette.px(2)
end

-- -> the menu's width and widget; the rows are built first, as the seps'
-- span (somewm) is the width they decide
local function build(s)
  local accent = ink.current().color
  local entries, parts = {}, {}
  local live = {}
  for i, t in ipairs(s.tags) do live[i] = { name = t.name } end
  for _, it in ipairs(menus.desk(live, config, require("vimado.bindings").installed)) do
    if it.section then entries[#entries + 1] = section(it.section)
    elseif it.sep then entries[#entries + 1] = false
    else
      local prefix = it.prefix
      if it.action == "layout" then prefix = layouts.glyph(awful.layout.get(s)) end
      local r, p = row(it, prefix, accent)
      entries[#entries + 1] = r
      parts[#parts + 1] = p
    end
  end
  local width = natural_width(parts, { screen = s, dpi = s.dpi })
  local list = wibox.widget{ layout = wibox.layout.fixed.vertical }
  for _, e in ipairs(entries) do list:add(e or sep(width - palette.px(2))) end
  local nahui = palette.skin == "nahui"
  local role = palette.role
  local frame = wibox.widget{
    {
      { list, top = palette.px(4), bottom = palette.px(4), widget = wibox.container.margin },
      strategy = "min", width = nahui and palette.px(240) or palette.px(220),
      widget = wibox.container.constraint,
    },
    bg = ground(), fg = palette.role.fg_1,
    shape = gears.shape.rectangle,
    [compat.BORDER_W] = nahui and palette.px(1) or palette.px(2),
    [compat.BORDER_C] = nahui and role.border_raised or palette.role.border_default,
    widget = wibox.container.background,
  }
  -- nahui: flat, no speech-bubble notch and no hard shadow (Menu/README.md)
  if nahui then return width, frame end
  return width, with_notch(ui.hard_shadow(frame, palette.px(2)))
end

function M.show()
  M.hide()
  local m = mouse.coords()
  local s = mouse.screen
  -- 4.3's fit gives the rows the width offered; somewm's measures them by
  -- content (narrower than the seps' span): take the natural width on both
  local width, w = build(s)
  local _, height = compat.fit({ screen = s, dpi = s.dpi }, w, width, s.workarea.height)
  -- frame's top-left at the pointer (mockup), kept inside the workarea
  local wa = s.workarea
  local x = math.max(wa.x, math.min(m.x, wa.x + wa.width - width))
  local top = palette.skin == "nahui" and 0 or NOTCH
  local y = math.max(wa.y, math.min(m.y - top, wa.y + wa.height - height))
  popup = wibox{ screen = s, x = x, y = y, width = width, height = height,
    ontop = true, visible = true, type = "popup_menu", bg = "#00000000", widget = w }
  grabber = awful.keygrabber.run(function(_, key, event)
    if event == "press" and key == "Escape" then M.hide() end
  end)
end

-- the command palette (mod+:) runs the same commands
M.actions = actions

-- clicking into a window (focus moves) dismisses the menu too
client.connect_signal("focus", function() M.hide() end)

return M
