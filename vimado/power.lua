-- vimado/power.lua — power · session confirm dialog (mockup app.jsx power
-- dialog, .mt-dialog.confirm over .awm-power-menu). Opened from the desk menu.
local awful = require("awful")
local compat = require("vimado.compat")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local ui = require("vimado.ui")
local skin = require("vimado.skin")
local draw = require("vimado.draw")

local P = {}
local backdrop, grabber

function P.hide()
  if grabber then awful.keygrabber.stop(grabber); grabber = nil end
  if backdrop then backdrop.visible = false; backdrop = nil end
end

function P.is_open() return backdrop ~= nil end

-- a button's command. In a trial window (a nested vimado) it would act on the
-- real machine, whatever config.power says: a toast names it instead
function P.run(cmd)
  if require("vimado.idle").may_act(os.getenv) then return awful.spawn.with_shell(cmd) end
  compat.notify{ title = "vimado", text = skin.t("power_trial"):format(gears.string.xml_escape(cmd)) }
end

-- the last action: manga's primary block, nahui's danger (Session/README.md)
local function button(label, primary, action)
  local role, nahui = palette.role, palette.skin == "nahui"
  local ground = nahui and role.surface_4 or role.bg
  local normal = primary and (nahui and { bg = role.danger, fg = role.accent_fg }
                                     or { bg = role.primary, fg = role.primary_fg })
                          or { bg = ground, fg = role.fg_1 }
  local hot = primary and (nahui and { bg = role.danger, fg = role.accent_fg }
                                  or { bg = role.primary_hover, fg = role.primary_fg })
                       or { bg = role.menu_active_bg, fg = role.menu_active_fg }
  local bgw = wibox.widget{
    {
      {
        { text = label, font = nahui and palette.fonts.ui or palette.fonts.mono, valign = "center",
          widget = wibox.widget.textbox },
        left = palette.px(nahui and 9 or 12), right = palette.px(nahui and 9 or 12), top = palette.px(5), bottom = palette.px(5), widget = wibox.container.margin,
      },
      -- a touch target (#471)
      strategy = "min", height = palette.metrics.hit_min, widget = wibox.container.constraint,
    },
    shape = gears.shape.rectangle,
    [compat.BORDER_W] = nahui and palette.px(1) or palette.px(2),
    [compat.BORDER_C] = nahui and (primary and role.danger or role.border_raised) or role.border_default,
    widget = wibox.container.background,
  }
  ui.hover(bgw, normal, hot)
  bgw:buttons(gears.table.join(awful.button({}, 1, function()
    P.hide()
    action()
  end)))
  return nahui and bgw or ui.hard_shadow(bgw, palette.px(2))
end

-- real session facts instead of the mockup's training-run copy (chrome only);
-- nahui names what the action closes (Session/README.md)
local function summary()
  local T = skin.t
  local n, tags = 0, {}
  for _, c in ipairs(client.get()) do
    n = n + 1
    for _, t in ipairs(c:tags()) do tags[t] = true end
  end
  local m = 0
  for _ in pairs(tags) do m = m + 1 end
  if n == 0 then return T("power_empty") end
  return string.format(T("power_open"),
    string.format(T(n == 1 and "power_win_1" or "power_win_n"), n),
    string.format(T(m == 1 and "power_tag_1" or "power_tag_n"), m))
end

local function dialog()
  local T, role = skin.t, palette.role
  local nahui = palette.skin == "nahui"
  -- manga: accent on the ink head. nahui: the head is surface-4, so the accent shows
  local accent = ink.current().color
  -- the head's margins are the ×'s own, so its target spans the head's
  -- height and is at least hit_min square (#471)
  local close = wibox.widget{
    {
      { markup = "<span size='large' foreground='" .. accent .. "'>×</span>", [compat.ALIGN] = "center", valign = "center",
        font = nahui and palette.fonts.ui or palette.fonts.mono, widget = wibox.widget.textbox },
      left = palette.px(14), right = palette.px(14), top = palette.px(6), bottom = palette.px(6), widget = wibox.container.margin,
    },
    strategy = "min", width = palette.metrics.hit_min, height = palette.metrics.hit_min, widget = wibox.container.constraint,
  }
  close:buttons(gears.table.join(awful.button({}, 1, P.hide)))

  local function spawn(cmd) return function() P.run(cmd) end end
  local foot = wibox.widget{
    button(T("power_cancel"), false, function() end),
    button(T("power_lock"), false, spawn(require("vimado.lock").command(config.power.lock,
      os.getenv("XDG_SESSION_ID"), config.theme, require("vimado.compat").somewm))),
    button(T("power_suspend"), false, spawn(config.power.suspend)),
    button(T("power_logout"), false, function() awesome.quit() end),
    button(T("power_reboot"), false, spawn(config.power.reboot)),
    button(T("power_shutdown"), true, spawn(config.power.shutdown)),
    spacing = palette.px(nahui and 6 or 8), layout = wibox.layout.fixed.horizontal,
  }

  local head_label = nahui
    and { markup = "<span foreground='" .. role.fg_2 .. "'>" .. T("power_head") .. "</span>",
          font = palette.fonts.ui_sm, widget = wibox.widget.textbox }
    or { markup = "<span letter_spacing='1400'>" .. T("power_head"):upper() .. "</span>",
         font = palette.fonts.mono_sm, widget = wibox.widget.textbox }
  local body
  if nahui then
    -- Dialog/README.md: Inter Tight 600 title in sentence case, no kaomoji or quote
    body = {
      { markup = "<span font_weight='600'>" .. T("power_title") .. "</span>",
        font = palette.fonts.title, widget = wibox.widget.textbox },
      draw.runs{ markup = summary(), font = palette.fonts.ui, fg = role.fg_2 },
      spacing = palette.px(8), layout = wibox.layout.fixed.vertical,
    }
  else
    body = {
      -- Pango size steps scale the palette fonts to the mockup's 22px / 28px
      { markup = "<span size='xx-large' foreground='" .. role.fg_3 .. "'>(￣ヘ￣)</span>",
        font = palette.fonts.mono, widget = wibox.widget.textbox },
      { markup = "<span size='x-large'>" .. T("power_title") .. "</span>", font = palette.fonts.title, widget = wibox.widget.textbox },
      draw.runs{ markup = summary(), font = palette.fonts.mono, fg = role.fg_1 },
      { markup = "<span size='large' foreground='" .. role.fg_3 .. "'>\"it'll all be here tomorrow.\" — probably</span>",
        font = palette.fonts.hand, widget = wibox.widget.textbox },
      spacing = palette.px(6), layout = wibox.layout.fixed.vertical,
    }
  end
  local body_widget = wibox.widget(body)

  local box = wibox.widget{
    {
      -- head: manga an ink bar with the tracked label, nahui a plain row; accent ×
      {
        nil,
        { head_label, left = palette.px(14), top = palette.px(6), bottom = palette.px(6), widget = wibox.container.margin },
        close,
        layout = wibox.layout.align.horizontal,
      },
      bg = nahui and role.surface_4 or role.primary, fg = nahui and role.fg_2 or role.primary_fg,
      widget = wibox.container.background,
    },
    {
      body_widget,
      left = palette.px(22), right = palette.px(22), top = palette.px(18), bottom = palette.px(14), widget = wibox.container.margin,
    },
    -- manga: 1.5px ink rule above the footer; nahui: a hairline
    { wibox.widget.textbox(), forced_height = nahui and palette.px(1) or palette.px(2),
      bg = nahui and role.border_raised or role.border_default, widget = wibox.container.background },
    {
      { nil, nil, foot, expand = "inside", layout = wibox.layout.align.horizontal },
      left = palette.px(nahui and 12 or 16), right = palette.px(nahui and 12 or 16), top = palette.px(10), bottom = palette.px(12), widget = wibox.container.margin,
    },
    layout = wibox.layout.fixed.vertical,
  }

  -- manga 460px (--wm-dialog-w), nahui 440px (Dialog/README.md). A constraint,
  -- not forced_width: 4.3 fits a forced_width widget's child at the offered
  -- width, so a summary that wraps at the dialog's was measured one line short
  -- and squeezed the buttons to blank strips (nahui at touch, #471)
  local framed = wibox.widget{
    { box, strategy = "exact", width = palette.px(nahui and 440 or 460), widget = wibox.container.constraint },
    bg = nahui and role.surface_4 or role.bg, fg = role.fg_1,
    shape = gears.shape.rectangle,
    [compat.BORDER_W] = nahui and palette.px(1) or palette.px(3),
    [compat.BORDER_C] = nahui and role.border_raised or role.border_default,
    widget = wibox.container.background,
  }
  return nahui and framed or ui.hard_shadow(framed, palette.px(6))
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
    ontop = true, visible = true, type = require("vimado.compat").cover_type(),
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
