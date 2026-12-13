-- vimado/notifications.lua — manga-styled naughty notifications (AwesomeWM 4.3).
-- Reproduces the design's dunst toast (styles.css .awm-toast): ink header bar
-- with an accent dot, a mono meta line, paper body, accent ✦ before the title,
-- 4px hard shadow (the skin's float shadow). Critical keeps the paper body with
-- an accent border; notifications from vimado AI paint in the `ai` tokens, an
-- MCP agent's in `agent`. args.vimado_toast (vimado.agent.toast_style + head) draws
-- the design's smaller Toast instead: a head strip and a line, no meta or title.
local naughty = require("naughty")
local compat = require("vimado.compat")
local beautiful = require("beautiful")
local wibox = require("wibox")
local gears = require("gears")
local abutton = require("awful.button")
local spawn = require("awful.spawn")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local ui = require("vimado.ui")
local owner = require("vimado.notify_owner")
local config = require("vimado.config")

local N = {}

-- px scale with density and DPI: setup() applies both before requiring this
local WIDTH  = palette.px(320)  -- .awm-toast width
local BORDER = palette.px(2)    -- drawn by the frame widget, not the wibox border
local SHADOW = palette.px(4)    -- manga float shadow: 4px 4px 0 ink
local AI_APP = "vimado AI"
local AGENT_APP = "agent"  -- vimado_notify and vimado/mcp/ack.lua
local EXTRA  = 2 * BORDER + SHADOW

-- head: { head_bg, head_fg } over the default colours; with `head` (the text)
-- it is a Toast's compact strip
local function header(n, app, accent, head)
  local strip = head and head.head
  local title = wibox.widget{
    markup = strip and ui.esc(strip) or string.format(
      '<span foreground="%s">●</span> <span letter_spacing="1400">NOTIFICATION · %s</span>',
      accent, ui.esc(app:upper())),
    font = strip and palette.skin ~= "manga" and palette.fonts.shell_xs or palette.fonts.mono_xs,
    widget = wibox.widget.textbox,
  }
  local close = wibox.widget{ text = "×", font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
  close:buttons(gears.table.join(abutton({}, 1, nil, function()
    naughty.destroy(n, naughty.notificationClosedReason.dismissedByUser)
  end)))
  return wibox.widget{
    {
      { nil, title, close, layout = wibox.layout.align.horizontal },
      left = palette.px(10), right = palette.px(10), top = palette.px(strip and 3 or 4), bottom = palette.px(strip and 3 or 4),
      widget = wibox.container.margin,
    },
    bg = head and head.head_bg or palette.role.primary, fg = head and head.head_fg or palette.role.primary_fg,
    widget = wibox.container.background,
  }, title:get_height_for_width(WIDTH, n.screen) + palette.px(strip and 6 or 8)
end

-- time · source; 4.3 naughty doesn't link a toast to its client, so no tag [n].
-- tile: { glyph, fg, bg } icon tile before it (ai, agent)
local function meta(n, app, bg, tile)
  tile = tile and string.format('<span foreground="%s" background="%s"> %s </span> ', tile.fg, tile.bg, tile.glyph) or ""
  local tb = wibox.widget{
    markup = tile .. ui.esc(string.format("%s · %s", os.date("%H:%M"), app:lower())),
    font = palette.fonts.mono_xs, widget = wibox.widget.textbox,
  }
  return wibox.widget{
    { tb, left = palette.px(10), right = palette.px(10), top = palette.px(4), bottom = palette.px(2), widget = wibox.container.margin },
    bg = bg, fg = palette.role.fg_3, widget = wibox.container.background,
  }, tb:get_height_for_width(WIDTH, n.screen) + palette.px(6)
end

-- 4.3 naughty has no widget template (request::display is 4.4+), so restyle
-- each box after notify() built it, then rerun its sizing.
local function restyle(n, args)
  local accent = ink.current().color
  -- the box's bg getter hands back a cairo pattern; resolve the preset's color
  local preset = args.preset or naughty.config.presets.normal
  local bg = args.bg or preset.bg or beautiful.notification_bg
  local app = args.appname or "awesome"
  local ai = app == AI_APP and beautiful.ai or nil
  local critical = preset == naughty.config.presets.critical
  -- the dot, ✦ and (critical) border take the tag accent; vimado AI takes `ai`
  local mark = ai and ai.fg or accent
  local edge = ai and ai.border or (critical and accent or palette.role.border_default)
  local tile = ai and { glyph = "✦", fg = ai.fg, bg = ai.soft } or nil
  local toast = args.vimado_toast
  local head_style = toast
  -- the agent's notification (components/Notification "agent"); the icon slot
  -- is nahui only (--wm-notify-icon-d). agent-soft head: nahui's primary is the
  -- accent amber, which the agent must never wear.
  if toast then
    edge = toast.edge
  elseif app == AGENT_APP then
    mark, edge = palette.role.agent, palette.role.agent
    head_style = { head_bg = palette.role.agent_soft, head_fg = palette.role.fg_1 }
    if palette.skin ~= "manga" then tile = { glyph = "⇄", fg = palette.role.fg_1, bg = palette.role.agent_soft } end
  end
  local star = mark
  local head, head_h = header(n, app, mark, head_style)
  local mline, meta_h
  if toast then meta_h = 0 else mline, meta_h = meta(n, app, bg, tile) end

  -- the ai primary action: the first action's ☛ link paints in `ai`. Read the
  -- layout before the box widget is replaced below.
  if ai and n.box.widget.children then
    local acts = n.box.widget.children[2]
    local first = acts and acts.children and acts.children[1]
    local atb = first and first.widget
    if atb and atb.get_text then
      atb:set_markup(string.format('<span foreground="%s">%s</span>', ai.fg,
        ui.esc(atb:get_text())))
    end
  end

  local stack = wibox.layout.fixed.vertical(head)
  if mline then stack:add(mline) end
  stack:add(wibox.widget{ n.box.widget, bg = bg, widget = wibox.container.background })
  local frame = wibox.widget{
    stack,
    margins = BORDER, color = edge, widget = wibox.container.margin,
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
  si.actions_total_height = si.actions_total_height + head_h + meta_h + EXTRA
  -- replace_text is the only public path to naughty's local update_size()
  naughty.replace_text(n, args.title, args.text or "")
end

function N.setup()
  naughty.config.padding = palette.px(14)
  naughty.config.spacing = palette.px(8)
  naughty.config.defaults.timeout      = 6
  naughty.config.defaults.margin       = palette.px(10)
  naughty.config.defaults.width        = WIDTH
  naughty.config.defaults.border_width = 0
  naughty.config.defaults.position     = "top_right"
  naughty.config.defaults.font         = palette.fonts.mono

  beautiful.notification_bg           = palette.role.bg
  beautiful.notification_fg           = palette.role.fg_1
  beautiful.notification_border_color = palette.role.border_default
  beautiful.notification_border_width = 0
  beautiful.notification_font         = palette.fonts.mono

  naughty.config.presets.normal.bg           = palette.role.bg
  naughty.config.presets.normal.fg           = palette.role.fg_1
  naughty.config.presets.normal.border_color = palette.role.border_default

  -- paper body; restyle draws the accent border
  naughty.config.presets.critical.bg           = palette.role.bg
  naughty.config.presets.critical.fg           = palette.role.fg_1
  naughty.config.presets.critical.border_color = palette.role.border_default

  naughty.config.presets.low.bg           = palette.role.surface_1
  naughty.config.presets.low.fg           = palette.role.fg_3
  naughty.config.presets.low.border_color = palette.role.border_subtle

  -- somewm has no naughty.notify (nor n.box) to restyle: its toasts stay stock
  -- until the widget port (#216)
  if not compat.somewm then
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

  N.check_owner()
end

-- last owner check (vimado.notify_owner.classify), nil until the first answer
local owner_state

-- a copy, so a reader (a future MCP tool) can't change what vimado knows
function N.owner_state() return owner_state and gears.table.clone(owner_state) end

-- Ask the bus who owns the name; warn and toast once if it isn't this awesome.
-- The toast is drawn by naughty directly, not sent over D-Bus, so it shows.
-- done(state) is optional.
function N.check_owner(done)
  local function unknown(err)
    gears.debug.print_warning("vimado.notifications: could not check the "
      .. owner.NAME .. " owner: " .. err)
  end
  -- a string means busctl didn't start (not installed); the callback never runs
  local err = spawn.easy_async(owner.CMD, function(stdout, stderr, _, code)
    local pid = owner.parse_pid(stdout)
    owner_state = owner.classify{ stdout = stdout, stderr = stderr, code = code,
      self_pid = owner.self_pid(), comm = pid and owner.read_comm(("/proc/%d/comm"):format(pid)) }
    -- the opt-out silences the warning only; owner_state is kept either way
    local warn = config.warn_notify_owner
    local msg = owner.describe(owner_state, warn)
    if msg then
      gears.debug.print_warning("vimado.notifications: " .. msg)
      compat.notify{ preset = naughty.config.presets.critical,
        title = "vimado · notifications", text = msg }
    elseif owner_state.status == "unknown" and warn ~= false then
      unknown(owner_state.error)
    end
    if done then done(N.owner_state()) end
  end)
  if type(err) == "string" then
    owner_state = { status = "unknown", error = err }
    if config.warn_notify_owner ~= false then unknown(err) end
    if done then done(N.owner_state()) end
  end
end

return N
