-- vimado/deskmenu.lua — right-click desktop menu (mockup app.jsx context menu,
-- colors_and_type.css .mt-menu.context). Entries come from vimado.menus.
local awful = require("awful")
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
  restart  = function() awesome.restart() end,
  config   = function() require("vimado.modes.cmd").open_config() end,
  daynight = function() require("vimado.daynightsync").toggle() end,
  tag      = function(i) require("vimado.modes.cmd").view_tag(i) end,
  power    = function() power.open() end,
  spawn    = function(cmd) awful.spawn(cmd) end,
}

function M.hide()
  if grabber then awful.keygrabber.stop(grabber); grabber = nil end
  if popup then popup.visible = false; popup = nil end
end

local function section(text)
  return wibox.widget{
    { markup = "<span letter_spacing='1400' foreground='" .. palette.role.fg_3 .. "'>"
        .. ui.esc(text:upper()) .. "</span>",
      font = palette.fonts.mono_xs, widget = wibox.widget.textbox },
    left = palette.px(12), right = palette.px(12), top = palette.px(6), bottom = palette.px(2), widget = wibox.container.margin,
  }
end

-- 1px dashed ink_4 rule with 5px above/below (.menu-sep)
local function sep()
  local w = wibox.widget.base.make_widget(nil, nil, { enable_properties = true })
  function w:fit(_, width) return width, palette.px(11) end
  function w:draw(_, cr, width, height)
    cr:set_source(gears.color(palette.role.border_subtle))
    cr:set_line_width(1)
    cr:set_dash({ 3, 3 }, 1, 0)
    cr:move_to(0, height / 2); cr:line_to(width, height / 2)
    cr:stroke()
  end
  return w
end

local function row(it, prefix, accent)
  local base = it.danger and accent or palette.role.fg_1
  local normal = { bg = palette.role.bg, fg = base }
  local hot = { bg = it.danger and accent or palette.role.menu_active_bg, fg = it.danger and palette.role.accent_fg or palette.role.menu_active_fg }
  local pre = wibox.widget{ forced_width = palette.px(14), font = palette.fonts.mono, widget = wibox.widget.textbox }
  local function paint_prefix(h)
    local c = it.danger and (h and palette.role.accent_fg or accent) or (h and accent or palette.role.fg_3)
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
-- edge, 22px in, with ink on its two upper sides; drawn over the border
local function with_notch(child)
  local w = wibox.widget.base.make_widget(nil, nil, { enable_properties = true })
  function w:fit(ctx, width, height)
    local cw, ch = wibox.widget.base.fit_widget(self, ctx, child, width, height - NOTCH)
    return cw, ch + NOTCH
  end
  function w:layout(_, width, height)
    return { wibox.widget.base.place_widget_at(child, 0, NOTCH, width, height - NOTCH) }
  end
  function w:after_draw_children(_, cr)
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
  end
  return w
end

local function build(s)
  local accent = ink.current().color
  local list = wibox.widget{ layout = wibox.layout.fixed.vertical }
  local parts = {}
  local live = {}
  for i, t in ipairs(s.tags) do live[i] = { name = t.name } end
  for _, it in ipairs(menus.desk(live, config)) do
    if it.section then list:add(section(it.section))
    elseif it.sep then list:add(sep())
    else
      local prefix = it.prefix
      if it.action == "layout" then prefix = layouts.glyph(awful.layout.get(s)) end
      local r, p = row(it, prefix, accent)
      list:add(r)
      parts[#parts + 1] = p
    end
  end
  local frame = wibox.widget{
    {
      { list, top = palette.px(4), bottom = palette.px(4), widget = wibox.container.margin },
      strategy = "min", width = palette.px(220), widget = wibox.container.constraint,
    },
    bg = palette.role.bg, fg = palette.role.fg_1,
    shape = gears.shape.rectangle, shape_border_width = palette.px(2), shape_border_color = palette.role.border_default,
    widget = wibox.container.background,
  }
  return with_notch(ui.hard_shadow(frame, palette.px(2))), parts
end

-- align rows claim whatever width fit() offers, so size the menu from the
-- widest row's natural parts: 12+12 row margins, 2+2 border, 2 shadow
local function natural_width(parts, ctx)
  local fit = function(w)
    return (wibox.widget.base.fit_widget(wibox.widget.base.no_parent_I_know_what_I_am_doing,
      ctx, w, math.huge, math.huge))
  end
  local widest = 0
  for _, p in ipairs(parts) do widest = math.max(widest, fit(p[1]) + fit(p[2])) end
  return math.max(palette.px(220), widest + palette.px(24)) + palette.px(4) + palette.px(2)
end

function M.show()
  M.hide()
  local m = mouse.coords()
  local s = mouse.screen
  local w, parts = build(s)
  local ctx = { screen = s, dpi = s.dpi }
  local width, height = wibox.widget.base.fit_widget(
    wibox.widget.base.no_parent_I_know_what_I_am_doing,
    ctx, w, natural_width(parts, ctx), s.workarea.height)
  -- frame's top-left at the pointer (mockup), kept inside the workarea
  local wa = s.workarea
  local x = math.max(wa.x, math.min(m.x, wa.x + wa.width - width))
  local y = math.max(wa.y, math.min(m.y - NOTCH, wa.y + wa.height - height))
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
