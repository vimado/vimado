-- vimado/power.lua — power · session confirm dialog (mockup app.jsx power
-- dialog, .mt-dialog.confirm over .awm-power-menu). Opened from the desk menu.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local ui = require("vimado.ui")
local draw = require("vimado.draw")

local P = {}
local backdrop, grabber

function P.hide()
  if grabber then awful.keygrabber.stop(grabber); grabber = nil end
  if backdrop then backdrop.visible = false; backdrop = nil end
end

local function button(label, primary, action)
  local normal = primary and { bg = palette.role.primary, fg = palette.role.primary_fg }
                          or { bg = palette.role.bg, fg = palette.role.fg_1 }
  local hot = primary and { bg = palette.role.primary_hover, fg = palette.role.primary_fg }
                       or { bg = palette.role.menu_active_bg, fg = palette.role.menu_active_fg }
  local bgw = wibox.widget{
    {
      { text = label, font = palette.fonts.mono, widget = wibox.widget.textbox },
      left = palette.px(12), right = palette.px(12), top = palette.px(5), bottom = palette.px(5), widget = wibox.container.margin,
    },
    shape = gears.shape.rectangle, shape_border_width = palette.px(2), shape_border_color = palette.role.border_default,
    widget = wibox.container.background,
  }
  ui.hover(bgw, normal, hot)
  bgw:buttons(gears.table.join(awful.button({}, 1, function()
    P.hide()
    action()
  end)))
  return ui.hard_shadow(bgw, palette.px(2))
end

-- real session facts instead of the mockup's training-run copy (chrome only)
local function summary()
  local n, tags = 0, {}
  for _, c in ipairs(client.get()) do
    n = n + 1
    for _, t in ipairs(c:tags()) do tags[t] = true end
  end
  local m = 0
  for _ in pairs(tags) do m = m + 1 end
  if n == 0 then return "nothing open. the desk is clean." end
  return string.format("you have <b>%d window%s</b> open on <b>%d tag%s</b>.",
    n, n == 1 and "" or "s", m, m == 1 and "" or "s")
end

local function dialog()
  local accent = ink.current().color
  local close = wibox.widget{ markup = "<span foreground='" .. accent .. "'>×</span>",
    font = palette.fonts.mono, widget = wibox.widget.textbox }
  close:buttons(gears.table.join(awful.button({}, 1, P.hide)))

  local function spawn(cmd) return function() awful.spawn.with_shell(cmd) end end
  local foot = wibox.widget{
    button("cancel", false, function() end),
    button("lock", false, spawn(require("vimado.lock").command(config.power.lock,
      os.getenv("XDG_SESSION_ID"), config.theme, require("vimado.compat").somewm))),
    button("suspend", false, spawn(config.power.suspend)),
    button("logout", false, function() awesome.quit() end),
    button("reboot", false, spawn(config.power.reboot)),
    button("shutdown", true, spawn(config.power.shutdown)),
    spacing = palette.px(8), layout = wibox.layout.fixed.horizontal,
  }

  local box = wibox.widget{
    {
      -- head: ink bar, uppercase tracked label, accent ×
      {
        {
          nil,
          { markup = "<span letter_spacing='1400'>POWER · SESSION</span>", font = palette.fonts.mono_sm, widget = wibox.widget.textbox },
          close,
          layout = wibox.layout.align.horizontal,
        },
        left = palette.px(14), right = palette.px(14), top = palette.px(6), bottom = palette.px(6), widget = wibox.container.margin,
      },
      bg = palette.role.primary, fg = palette.role.primary_fg, widget = wibox.container.background,
    },
    {
      {
        -- Pango size steps scale the palette fonts to the mockup's 22px / 28px
        { markup = "<span size='xx-large' foreground='" .. palette.role.fg_3 .. "'>(￣ヘ￣)</span>",
          font = palette.fonts.mono, widget = wibox.widget.textbox },
        { markup = "<span size='x-large'>really, clock out?</span>", font = palette.fonts.title, widget = wibox.widget.textbox },
        draw.runs{ markup = summary(), font = palette.fonts.mono, fg = palette.role.fg_1 },
        { markup = "<span size='large' foreground='" .. palette.role.fg_3 .. "'>\"it'll all be here tomorrow.\" — probably</span>",
          font = palette.fonts.hand, widget = wibox.widget.textbox },
        spacing = palette.px(6), layout = wibox.layout.fixed.vertical,
      },
      left = palette.px(22), right = palette.px(22), top = palette.px(18), bottom = palette.px(14), widget = wibox.container.margin,
    },
    -- 1.5px ink rule above the footer
    { wibox.widget.textbox(), forced_height = palette.px(2), bg = palette.role.border_default, widget = wibox.container.background },
    {
      { nil, nil, foot, expand = "inside", layout = wibox.layout.align.horizontal },
      left = palette.px(16), right = palette.px(16), top = palette.px(10), bottom = palette.px(12), widget = wibox.container.margin,
    },
    layout = wibox.layout.fixed.vertical,
  }

  local framed = wibox.widget{
    box, forced_width = palette.px(460), bg = palette.role.bg, fg = palette.role.fg_1,
    shape = gears.shape.rectangle, shape_border_width = palette.px(3), shape_border_color = palette.role.border_default,
    widget = wibox.container.background,
  }
  return ui.hard_shadow(framed, palette.px(6))
end

-- the manga scrim's screentone (.wm-ht.h30): 1.2px halftone-ink dots on a
-- 7px grid at 60%, as one repeated tile (a dot per 7px over a 4K screen is
-- ~170k arcs), painted as a vimado.draw canvas the size of the scrim g, under
-- the dialog.
local function screentone(g)
  local cairo = require("lgi").cairo
  local step = palette.dpx(7)
  local tile = cairo.ImageSurface.create(cairo.Format.ARGB32, step, step)
  local tc = cairo.Context(tile)
  tc:set_source(gears.color(palette.role.halftone_ink .. "99"))
  -- unrounded: dpx would snap 1.2 to 1 or 2 and swing the tone with the DPI
  tc:arc(step / 2, step / 2, 1.2 * palette.metrics.dpi_scale, 0, 2 * math.pi)
  tc:fill()
  local pat = cairo.Pattern.create_for_surface(tile)
  pat:set_extend(cairo.Extend.REPEAT)
  return draw.canvas{ name = "vimado.power.screentone",
    size = function() return g.width, g.height end,
    paint = function(_, cr)
      cr:set_source(pat)
      cr:paint()
    end }
end

function P.open()
  P.hide()
  local manga = palette.skin == "manga"
  local s = awful.screen.focused()
  local g = s.geometry
  backdrop = wibox{ screen = s, x = g.x, y = g.y, width = g.width, height = g.height,
    ontop = true, visible = true, type = "splash",
    -- components/Session scrim: manga a 40% ink wash under screentone,
    -- nahui 45% black
    bg = manga and palette.role.fg_1 .. "66" or palette.scrim_nahui }
  local d = dialog()
  local centred = wibox.widget{ d, widget = wibox.container.place }
  backdrop.widget = manga and wibox.widget{ screentone(g), centred, layout = wibox.layout.stack } or centred
  -- presses reach every widget under the pointer, the backdrop included:
  -- flag presses on the dialog so only a click outside it closes
  local inside = false
  d:connect_signal("button::press", function() inside = true end)
  backdrop:connect_signal("button::release", function()
    if not inside then P.hide() end
    inside = false
  end)
  grabber = awful.keygrabber.run(function(_, key, event)
    if event == "press" and key == "Escape" then P.hide() end
  end)
end

return P
