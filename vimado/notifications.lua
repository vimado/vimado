-- vimado/notifications.lua — manga-styled naughty notifications (AwesomeWM 4.3).
-- Reproduces the design's dunst toast (styles.css .awm-toast): ink header bar
-- with an accent dot, paper body, accent ✦ before the title, 2px hard shadow.
local naughty = require("naughty")
local beautiful = require("beautiful")
local wibox = require("wibox")
local gears = require("gears")
local abutton = require("awful.button")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local ui = require("vimado.ui")

local N = {}

local WIDTH  = 320  -- .awm-toast width
local BORDER = 2    -- drawn by the frame widget, not the wibox border
local SHADOW = 2    -- --shadow-paper: 2px 2px 0 ink
local EXTRA  = 2 * BORDER + SHADOW

local function header(n, app, accent)
  local title = wibox.widget{
    markup = string.format(
      '<span foreground="%s">●</span> <span letter_spacing="1400">NOTIFICATION · %s</span>',
      accent, ui.esc(app:upper())),
    font = palette.fonts.mono_xs, widget = wibox.widget.textbox,
  }
  local close = wibox.widget{ text = "×", font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
  close:buttons(gears.table.join(abutton({}, 1, nil, function()
    naughty.destroy(n, naughty.notificationClosedReason.dismissedByUser)
  end)))
  return wibox.widget{
    {
      { nil, title, close, layout = wibox.layout.align.horizontal },
      left = 10, right = 10, top = 4, bottom = 4, widget = wibox.container.margin,
    },
    bg = palette.ink, fg = palette.paper, widget = wibox.container.background,
  }, title:get_height_for_width(WIDTH, n.screen) + 8
end

-- 4.3 naughty has no widget template (request::display is 4.4+), so restyle
-- each box after notify() built it, then rerun its sizing.
local function restyle(n, args)
  local accent = ink.current().color
  -- the box's bg getter hands back a cairo pattern; resolve the preset's color
  local preset = args.preset or naughty.config.presets.normal
  local bg = args.bg or preset.bg or beautiful.notification_bg
  -- the design has no critical toast: on the red body the tag accent would be
  -- illegible, so the ✦ takes the body's text color there
  local critical = preset == naughty.config.presets.critical
  local star = critical and (args.fg or preset.fg or palette.paper) or accent
  local head, head_h = header(n, args.appname or "awesome", accent)

  local frame = wibox.widget{
    {
      head,
      { n.box.widget, bg = bg, widget = wibox.container.background },
      layout = wibox.layout.fixed.vertical,
    },
    margins = BORDER, color = palette.ink, widget = wibox.container.margin,
  }
  n.box.border_width = 0
  n.box.bg = "#00000000"  -- the shadow's corners show the desk (pseudo-transparency)
  n.box.widget = ui.hard_shadow(frame, SHADOW)

  local tb = n.textbox
  -- naughty escapes the title, so the accent ✦ goes in at the markup level.
  -- Tied to 4.3's set_text, which builds '<b>title</b>text'; if that markup
  -- fails to parse, naughty falls back to plain text and the ✦ is dropped.
  if args.title and args.title ~= "" then
    local set = tb.set_markup_silently
    tb.set_markup_silently = function(self, m)
      return set(self, (m:gsub("^<b>", '<span foreground="' .. star .. '">✦</span> <b>', 1)))
    end
  end
  -- naughty sizes from the textbox; the frame eats EXTRA px of its width
  local get_h = tb.get_height_for_width
  tb.get_height_for_width = function(self, w, s) return get_h(self, w - EXTRA, s) end

  local si = n.size_info
  si.width = (si.width or WIDTH) + EXTRA
  si.border_width = 0
  si.actions_total_height = si.actions_total_height + head_h + EXTRA
  -- replace_text is the only public path to naughty's local update_size()
  naughty.replace_text(n, args.title, args.text or "")
end

function N.setup()
  naughty.config.padding = 14
  naughty.config.spacing = 8
  naughty.config.defaults.timeout      = 6
  naughty.config.defaults.margin       = 10
  naughty.config.defaults.width        = WIDTH
  naughty.config.defaults.border_width = 0
  naughty.config.defaults.position     = "top_right"
  naughty.config.defaults.font         = palette.fonts.mono

  beautiful.notification_bg           = palette.paper
  beautiful.notification_fg           = palette.ink
  beautiful.notification_border_color = palette.ink
  beautiful.notification_border_width = 0
  beautiful.notification_font         = palette.fonts.mono

  naughty.config.presets.normal.bg           = palette.paper
  naughty.config.presets.normal.fg           = palette.ink
  naughty.config.presets.normal.border_color = palette.ink

  naughty.config.presets.critical.bg           = palette.ansi.red
  naughty.config.presets.critical.fg           = palette.paper
  naughty.config.presets.critical.border_color = palette.ink

  naughty.config.presets.low.bg           = palette.paper_2
  naughty.config.presets.low.fg           = palette.ink_3
  naughty.config.presets.low.border_color = palette.ink_4

  local notify = naughty.notify
  naughty.notify = function(args)
    local n = notify(args)
    if n and n.box and n.textbox then  -- nil when rejected or no screen
      local ok, err = pcall(restyle, n, args)
      if not ok then io.stderr:write("vimado.notifications: ", tostring(err), "\n") end
    end
    return n
  end
end

return N
