-- vimado/notifications.lua — manga-styled naughty notifications (AwesomeWM 4.3).
-- Under nahui (#479) both backends draw one card instead (nahui_card): surface-4 body,
-- 1px border-strong frame with a 2px accent (ai / agent) left edge, a 32px soft tile
-- with a line icon, title, body, mono meta, buttons; no head strip, no shadow.
-- Reproduces the design's dunst toast (styles.css .awm-toast): ink header bar
-- with an accent dot, a mono meta line, paper body, accent ✦ before the title,
-- 4px hard shadow (the skin's float shadow). Critical keeps the paper body with
-- an accent border; notifications from vimado AI paint in the `ai` tokens, an
-- MCP agent's in `agent`. args.vimado_toast (vimado.agent.toast_style + head) draws
-- the design's smaller Toast instead: a head strip and a line, no meta or title.
-- On awesome 4.3 each naughty.notify box is restyled after the fact; somewm and
-- awesome's development branch (#589) have no use for it, so a request::display
-- handler builds the same toast (#398).
-- The `notifications` knob (#654, vimado/notifyrules.lua): the first matching
-- rule sets a toast's preset, ink, timeout or drops it, before naughty builds
-- it (4.3: in the notify wrapper; somewm, git: request::preset); the skin's
-- template, when set, draws the toast instead, vimado's own when it raises or
-- returns nil.
local naughty = require("naughty")
local T = require("vimado.skin").t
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
local nrules = require("vimado.notifyrules")
local guard = require("vimado.guard")

local N = {}

-- px scale with density and DPI: setup() applies both before requiring this
local WIDTH  = palette.px(320)  -- .awm-toast width
local BORDER = palette.px(2)    -- drawn by the frame widget, not the wibox border
local SHADOW = palette.px(4)    -- manga float shadow: 4px 4px 0 ink
local AI_APP = "vimado AI"
local AGENT_APP = "agent"  -- vimado_notify and vimado/mcp/ack.lua
local EXTRA  = 2 * BORDER + SHADOW
local NAHUI_WIDTH = palette.px(340)  -- .wm-notify width

-- somewm: Clay draws a textbox's markup as one run, so a line of differently
-- coloured runs is a row of textboxes. part: { text, fg, bg }
local function runs(font, parts)
  local row = wibox.layout.fixed.horizontal()
  for _, p in ipairs(parts) do
    local tb = wibox.widget{ text = p.text, font = font, widget = wibox.widget.textbox }
    row:add((p.fg or p.bg) and wibox.widget{ tb, fg = p.fg, bg = p.bg, widget = wibox.container.background } or tb)
  end
  return row
end

-- head: { head_bg, head_fg } over the default colours; with `head` (the text)
-- it is a Toast's compact strip
local function header(n, app, accent, head)
  local strip = head and head.head
  local font = palette.fonts.mono_xs
  local title
  if compat.somewm and not strip then
    -- no letter_spacing there (Clay has no field for it)
    title = runs(font, { { text = "●", fg = accent }, { text = " NOTIFICATION · " .. app:upper() } })
  else
    title = wibox.widget{
      markup = strip and ui.esc(strip) or string.format(
        '<span foreground="%s">●</span> <span letter_spacing="1400">NOTIFICATION · %s</span>',
        accent, ui.esc(app:upper())),
      font = font,
      widget = wibox.widget.textbox,
    }
  end
  local close = wibox.widget{ text = "×", font = palette.fonts.ui_xs, widget = wibox.widget.textbox }
  -- somewm and git: a click anywhere on the box closes it (display below)
  if not compat.objects() then
    close:buttons(gears.table.join(abutton({}, 1, nil, function()
      naughty.destroy(n, naughty.notificationClosedReason.dismissedByUser)
    end)))
  end
  return wibox.widget{
    {
      { nil, title, close, layout = wibox.layout.align.horizontal },
      left = palette.px(10), right = palette.px(10), top = palette.px(strip and 3 or 4), bottom = palette.px(strip and 3 or 4),
      widget = wibox.container.margin,
    },
    bg = head and head.head_bg or palette.role.primary, fg = head and head.head_fg or palette.role.primary_fg,
    widget = wibox.container.background,
  }, not compat.somewm and title:get_height_for_width(WIDTH, n.screen) + palette.px(strip and 6 or 8) or nil
end

-- time · source; 4.3 naughty doesn't link a toast to its client, so no tag [n].
-- tile: { glyph, fg, bg } icon tile before it (ai, agent)
local function meta(n, app, bg, tile)
  local line = string.format("%s · %s", os.date("%H:%M"), app:lower())
  if compat.somewm then
    local parts = { { text = line } }
    if tile then table.insert(parts, 1, { text = " " .. tile.glyph .. " ", fg = tile.fg, bg = tile.bg }); parts[2].text = " " .. line end
    return wibox.widget{
      { runs(palette.fonts.ui_xs, parts), left = palette.px(10), right = palette.px(10), top = palette.px(4), bottom = palette.px(2), widget = wibox.container.margin },
      bg = bg, fg = palette.role.fg_3, widget = wibox.container.background,
    }
  end
  tile = tile and string.format('<span foreground="%s" background="%s"> %s </span> ', tile.fg, tile.bg, tile.glyph) or ""
  local tb = wibox.widget{
    markup = tile .. ui.esc(line),
    font = palette.fonts.ui_xs, widget = wibox.widget.textbox,
  }
  return wibox.widget{
    { tb, left = palette.px(10), right = palette.px(10), top = palette.px(4), bottom = palette.px(2), widget = wibox.container.margin },
    bg = bg, fg = palette.role.fg_3, widget = wibox.container.background,
  }, tb:get_height_for_width(WIDTH, n.screen) + palette.px(6)
end

-- a toast's colours and parts from its notify args, on both backends. somewm's
-- D-Bus side names the preset by args.urgency only; 4.3 never sets it.
local function look(args)
  -- a rule's ink (#654) over the tag's
  local cur = args.vimado_ink or ink.current()
  local accent = cur.color
  local presets = naughty.config.presets
  -- the box's bg getter hands back a cairo pattern; resolve the preset's color
  local preset = args.preset or presets[args.urgency] or presets.normal
  local bg = args.bg or preset.bg or beautiful.notification_bg
  local app = args.appname or "awesome"
  local ai = app == AI_APP and beautiful.ai or nil
  local critical = preset == presets.critical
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
  elseif ai then
    -- the head band too: nahui's primary is the accent amber, never on an AI toast
    head_style = { head_bg = ai.soft, head_fg = ai.fg }
  elseif app == AGENT_APP then
    mark, edge = palette.role.agent, palette.role.agent
    head_style = { head_bg = palette.role.agent_soft, head_fg = palette.role.fg_1 }
    if palette.skin ~= "manga" then tile = { glyph = "⇄", fg = palette.role.fg_1, bg = palette.role.agent_soft } end
  end
  local lk = { preset = preset, bg = bg, app = app, ai = ai, mark = mark, edge = edge, tile = tile,
    toast = toast, head_style = head_style, critical = critical }
  if palette.skin ~= "manga" then
    -- nahui's card (#479): surface-4 body, border-strong frame, an accent left
    -- edge (ai and agent keep their own inks), the icon tile in the soft wash
    local role = palette.role
    lk.nahui = true
    if not toast then lk.bg = role.surface_4 end
    if not (toast or ai or critical or app == AGENT_APP) then lk.edge = role.border_raised end
    lk.bar = ai and ai.fg or app == AGENT_APP and role.agent or accent
    lk.badge = ai and { icon = "spark", fg = ai.fg, bg = ai.soft }
      or app == AGENT_APP and { icon = "agent", fg = role.fg_1, bg = role.agent_soft }
      or { icon = "notify", fg = accent, bg = cur.soft }
  end
  return lk
end

-- 4.3 naughty's box text (its set_text) without the title: markup with <br>
-- kept, else escaped, else plain
local ESC = { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;" }
local function set_message(tb, text)
  if tb:set_markup_silently((text:gsub("<br.->", "\n"))) then return end
  if tb:set_markup_silently((text:gsub("[<>&]", ESC))) then return end
  tb:set_text(text)
end

-- nahui: the Notification card (components/Notification, #479), one widget on
-- both backends. c: { title, message, icon, actions = { { name, run } },
-- close = fn }; lk from look(). 1px frame with a 2px left edge, a 32px tile,
-- title, body, the mono meta line, button actions; a vimado_toast (the agent's)
-- keeps its head strip and swaps the tile for its mood glyph. No shadow: the
-- soft one needs a compositor, as in the OSD card.
local function nahui_card(n, c, lk)
  local role, px = palette.role, palette.px
  local function text(font, fg, markup)
    return wibox.widget{
      { markup = markup, font = font, widget = wibox.widget.textbox },
      fg = fg, widget = wibox.container.background,
    }
  end
  local function glyph(id, color, size)
    return require("vimado.lineicon").new(id, color, size)
  end
  local col = wibox.layout.fixed.vertical()
  if c.title and c.title ~= "" then
    col:add(text(palette.fonts.ui, role.fg_1, "<b>" .. ui.esc(c.title) .. "</b>"))
  end
  if c.message and c.message ~= "" then
    local m = wibox.widget{ font = palette.fonts.ui, widget = wibox.widget.textbox }
    set_message(m, c.message)
    col:add(wibox.widget{ { m, fg = lk.toast and lk.toast.body_fg or role.fg_2, widget = wibox.container.background },
      top = c.title and c.title ~= "" and px(4) or 0, widget = wibox.container.margin })
  end
  local body
  if lk.toast then
    local mood = lk.toast.mood_icon
    body = wibox.widget{
      mood and { { glyph(mood, lk.toast.mood, px(14)), valign = "top", widget = wibox.container.place },
                 right = px(8), widget = wibox.container.margin } or nil,
      col, layout = wibox.layout.fixed.horizontal,
    }
  else
    col:add(wibox.widget{ text(palette.fonts.mono_xs, role.fg_2,
      ui.esc(string.format("%s · %s", os.date("%H:%M"), lk.app:lower()))),
      top = px(8), widget = wibox.container.margin })
    local acts = wibox.layout.fixed.horizontal()
    acts.spacing = px(8)
    for i, a in ipairs(c.actions or {}) do
      local ink_ = i == 1 and lk.ai and lk.ai.fg or role.fg_1
      local btn = wibox.widget{
        { { text(palette.fonts.ui_sm, ink_, ui.esc(a.name or "")), left = px(10), right = px(10), top = px(4), bottom = px(4),
            widget = wibox.container.margin },
          bg = role.surface_4, widget = wibox.container.background },
        margins = px(1), color = i == 1 and lk.ai and lk.ai.fg or role.border_raised, widget = wibox.container.margin,
      }
      btn:buttons(gears.table.join(abutton({}, 1, nil, a.run)))
      acts:add(btn)
    end
    if #(c.actions or {}) > 0 then col:add(wibox.widget{ acts, top = px(12), widget = wibox.container.margin }) end
    local b = lk.badge
    local mark = c.icon and wibox.widget{ image = c.icon, resize = true, forced_width = px(20), forced_height = px(20),
      widget = wibox.widget.imagebox } or glyph(b.icon, b.fg, px(16))
    local tile = wibox.widget{
      { mark, halign = "center", valign = "center", widget = wibox.container.place },
      bg = b.bg, forced_width = px(32), forced_height = px(32), widget = wibox.container.background,
    }
    body = wibox.widget{
      { tile, valign = "top", widget = wibox.container.place },
      { col, left = px(12), widget = wibox.container.margin },
      layout = wibox.layout.fixed.horizontal,
    }
  end
  local pad_v, pad_h = px(lk.toast and 10 or 14), px(lk.toast and 12 or 16)
  local inner = wibox.widget{ body, left = pad_h, right = pad_h, top = pad_v, bottom = pad_v, widget = wibox.container.margin }
  local stack = wibox.layout.fixed.vertical()
  if lk.toast then stack:add((header(n, lk.app, lk.mark, lk.head_style))) end
  stack:add(wibox.widget{ inner, bg = lk.bg, widget = wibox.container.background })
  return wibox.widget{
    { { stack, widget = wibox.container.background }, left = px(2), color = lk.bar, widget = wibox.container.margin },
    left = 0, top = px(1), right = px(1), bottom = px(1), color = lk.edge, widget = wibox.container.margin,
  }
end

-- 4.3: a box's actions (name -> fn) as a list in name order
local function box_actions(args)
  local actions = {}
  for name, run in pairs(args.actions or {}) do actions[#actions + 1] = { name = name, run = run } end
  table.sort(actions, function(a, b) return a.name < b.name end)
  return actions
end

-- 4.3: a widget of vimado's (the nahui card) or the user's template replaces
-- naughty's box widget, sized from its own fit (naughty's sizing knows only
-- its textbox); a click on it closes the toast
local function replace_box(n, args, card, width)
  card:buttons(gears.table.join(abutton({}, 1, nil, function()
    naughty.destroy(n, naughty.notificationClosedReason.dismissedByUser)
  end)))
  local scr = n.screen
  local _, h = compat.fit({ screen = scr, dpi = scr.dpi }, card, width, 100000)
  n.box.border_width = 0
  n.box.widget = wibox.widget{ card, width = width, strategy = "exact", widget = wibox.container.constraint }
  local si = n.size_info
  si.width, si.height, si.border_width, si.actions_total_height = width, h, 0, 0
  naughty.replace_text(n, args.title, args.text or "")
end

-- nahui on 4.3: the card in place of naughty's box widget
local function restyle_nahui(n, args, lk)
  local card = nahui_card(n, { title = args.title, message = args.text, actions = box_actions(args),
    icon = n.iconbox and n.iconbox.image }, lk)
  replace_box(n, args, card, NAHUI_WIDTH)
end

-- the user's template for this skin (#654), guarded in setup()
local template

-- the template's ctx (docs/CUSTOMIZING.md "Notifications"): look, the toast's
-- colours; notification, what it says. Plain tables on both backends.
local function template_ctx(lk, note)
  return {
    look = { skin = palette.skin, accent = lk.mark, bg = lk.bg, fg = lk.preset.fg or palette.role.fg_1,
      edge = lk.edge, critical = lk.critical, width = lk.nahui and NAHUI_WIDTH or WIDTH },
    notification = note,
  }
end

-- 4.3: a toast's urgency name: the D-Bus hint, else which preset it names
local function urgency_of(args)
  local u = args.urgency or args.freedesktop_hints and args.freedesktop_hints.urgency
  if u == nil then
    for name in pairs(nrules.URGENCIES) do
      if args.preset == naughty.config.presets[name] then return name end
    end
  end
  return nrules.urgency(u)
end

-- what a matched rule sets, into a copy of the notify args (both backends);
-- args itself when no rule matched
local function ruled(args, r)
  if not r then return args end
  local out = {}
  for k, v in pairs(args) do out[k] = v end
  -- a preset brings its timeout, over the sender's (as on somewm); a rule's own beats both
  if r.preset then out.preset, out.timeout = naughty.config.presets[r.preset], nil end
  if r.timeout then out.timeout = r.timeout end
  if r.ink then out.vimado_ink = { color = palette.ansi[r.ink], soft = palette.ansi_soft[r.ink] } end
  return out
end

-- 4.3 naughty has no widget template (request::display is 4.4+), so restyle
-- each box after notify() built it, then rerun its sizing.
local function restyle(n, args)
  local lk = look(args)
  local w = template and template(template_ctx(lk, { app = lk.app, title = args.title, message = args.text,
    icon = n.iconbox and n.iconbox.image, urgency = urgency_of(args), actions = box_actions(args) }))
  if w then return replace_box(n, args, w, lk.nahui and NAHUI_WIDTH or WIDTH) end
  if lk.nahui then return restyle_nahui(n, args, lk) end
  local bg, app, ai, edge, toast = lk.bg, lk.app, lk.ai, lk.edge, lk.toast
  local star = lk.mark
  local head, head_h = header(n, app, lk.mark, lk.head_style)
  local mline, meta_h
  if toast then meta_h = 0 else mline, meta_h = meta(n, app, bg, lk.tile) end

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

-- somewm: the toast restyle() makes of a 4.3 box, built whole for
-- naughty.layout.box: head, meta, then 4.3's body (icon, text, ☛ actions) in
-- the preset's colours, framed and shadowed (vimado/draw, via ui.hard_shadow)
local function toast_widget(n, args, close)
  local lk = look(args)
  local actions = {}
  for _, a in ipairs(n.actions or {}) do
    actions[#actions + 1] = { name = a.name, run = function() close(function() a:invoke(n) end) end }
  end
  local own = template and template(template_ctx(lk, { app = n.app_name or lk.app, title = n.title, message = n.message,
    icon = n.icon, urgency = nrules.urgency(n.urgency or args.urgency), actions = actions }))
  if own then
    return wibox.widget{
      { own, width = lk.nahui and NAHUI_WIDTH or WIDTH, strategy = "exact", widget = wibox.container.constraint },
      widget = wibox.container.background,
    }
  end
  if lk.nahui then
    return wibox.widget{
      { nahui_card(n, { title = n.title, message = n.message, icon = n.icon, actions = actions }, lk),
        width = NAHUI_WIDTH, strategy = "exact", widget = wibox.container.constraint },
      widget = wibox.container.background,
    }
  end
  local defaults = naughty.config.defaults
  local margin = args.margin or lk.preset.margin or defaults.margin
  local font = args.font or lk.preset.font or defaults.font
  local fg = args.fg or lk.preset.fg or beautiful.notification_fg
  -- 4.3's one textbox, '<b>title\n</b>text', as an accent ✦ and the title
  -- in a row over the message
  local title, message = n.title or "", n.message or ""
  local tb = wibox.layout.fixed.vertical()
  if title ~= "" then
    tb:add(runs(font, { { text = "✦", fg = lk.mark }, { text = " " .. title } }))
  end
  if message ~= "" then
    local m = wibox.widget{ font = font, widget = wibox.widget.textbox }
    set_message(m, message)
    tb:add(m)
  end
  local row = wibox.layout.fixed.horizontal()
  if n.icon then
    local size = n.icon_size or beautiful.notification_icon_size
    row:add(wibox.widget{
      { image = n.icon, resize = size ~= nil, forced_width = size, forced_height = size,
        widget = wibox.widget.imagebox },
      margins = margin, widget = wibox.container.margin })
  end
  row:add(wibox.widget{ tb, margins = margin, widget = wibox.container.margin })
  local content = wibox.layout.fixed.vertical(row)
  -- the ai primary action: the first action's ☛ link paints in `ai`
  for i, a in ipairs(n.actions or {}) do
    local label = string.format("☛ <u>%s</u>", ui.esc(a.name or ""))
    if i == 1 and lk.ai then label = string.format('<span foreground="%s">%s</span>', lk.ai.fg, label) end
    local act = wibox.widget{
      { markup = label, font = font, valign = "middle", widget = wibox.widget.textbox },
      margins = margin, widget = wibox.container.margin }
    act:buttons(gears.table.join(abutton({}, 1, nil, function() close(function() a:invoke(n) end) end)))
    content:add(act)
  end
  local stack = wibox.layout.fixed.vertical((header(n, lk.app, lk.mark, lk.head_style)))
  if not lk.toast then stack:add((meta(n, lk.app, lk.bg, lk.tile))) end
  stack:add(wibox.widget{ content, bg = lk.bg, fg = fg, widget = wibox.container.background })
  return ui.hard_shadow(wibox.widget{
    { stack, width = WIDTH, strategy = "exact", widget = wibox.container.constraint },
    margins = BORDER, color = lk.edge, widget = wibox.container.margin,
  }, SHADOW)
end

-- somewm stacks the boxes from the output's corner, over the wibar and the
-- gutter; 4.3 kept them in the workarea. naughty rewrites every box's
-- attachment whenever one opens or closes, so inset them again after it.
local boxes = setmetatable({}, { __mode = "k" })
-- somewm, git: the rule request::preset matched per notification, for display
local rules_of = setmetatable({}, { __mode = "k" })
local function inset()
  local pad = naughty.config.padding
  for b in pairs(boxes) do
    local a, s = b.drawin.attachment, b.screen
    if type(a) == "table" and s and s.valid then
      local g, wa = s.geometry, s.workarea
      local x = a.x < 0 and -(pad + g.x + g.width - wa.x - wa.width) or a.x > 0 and pad + wa.x - g.x or 0
      local y = a.y < 0 and -(pad + g.y + g.height - wa.y - wa.height) or a.y > 0 and pad + wa.y - g.y or 0
      if a.x ~= x or a.y ~= y then
        a.x, a.y = x, y
        b.drawin.attachment = a
      end
    end
  end
end

-- 4.3 naughty places a box on the workarea of that moment and again only when
-- another opens or closes: a toast from before the bars (the welcome, a config
-- or startup error) would stay on them. Move each stack with its corner.
local function follow(s, old)
  local wa = s.workarea
  local dx, dy = wa.x - old.x, wa.y - old.y
  local dw, dh = wa.width - old.width, wa.height - old.height
  for pos, list in pairs(naughty.notifications[s] or {}) do
    local x = pos:match("right") and dx + dw or pos:match("middle") and dx + dw / 2 or dx
    local y = pos:match("bottom") and dy + dh or dy
    for _, n in ipairs(list) do
      local g = n.box:geometry()
      n.box:geometry({ x = g.x + x, y = g.y + y })
    end
  end
end

-- somewm's request::display: one naughty.layout.box per notification. A
-- click anywhere closes it, an action's click runs that action instead; a
-- failed build falls back to naughty's stock box, so the toast still shows.
local function display(n, _, args)
  local gone, box = false, nil
  -- naughty's finish() runs after this handler: inset once it has. Drop the
  -- box now: a weak key outlives its finalized drawin by one GC cycle (Lua
  -- 5.3), and inset would index that drawin (#402)
  n:connect_signal("destroyed", function()
    gone = true
    if box then boxes[box] = nil end
    if compat.somewm then gears.timer.delayed_call(inset) end
  end)
  local function close(run) if not gone then run() end end
  local reasons = naughty.notification_closed_reason
  local ok, w = pcall(toast_widget, n, ruled(args or {}, rules_of[n]), close)
  if not ok then
    io.stderr:write("vimado.notifications: ", tostring(w), "\n")
    return naughty.layout.box{ notification = n }
  end
  -- the development branch's box looks its background up by id, which only a
  -- declarative root answers (#589)
  if not w.get_children_by_id then w = wibox.widget{ w, widget = wibox.container.background } end
  box = naughty.layout.box{ notification = n, widget_template = w, bg = "#00000000", border_width = 0 }
  if not box then return end
  if compat.somewm then
    boxes[box] = true
    inset()
  end
  box:buttons(gears.table.join(
    abutton({}, 1, nil, function() close(function() n:destroy(reasons.dismissed_by_user) end) end),
    abutton({}, 3, nil, function() close(function() n:destroy(reasons.silent) end) end)))
end

function N.setup()
  naughty.config.padding = palette.px(14)
  naughty.config.spacing = palette.px(8)
  naughty.config.defaults.timeout      = 6
  naughty.config.defaults.margin       = palette.px(10)
  naughty.config.defaults.width        = WIDTH
  naughty.config.defaults.border_width = 0
  naughty.config.defaults.position     = "top_right"
  naughty.config.defaults.font         = palette.fonts.ui

  beautiful.notification_bg           = palette.role.bg
  beautiful.notification_fg           = palette.role.fg_1
  beautiful.notification_border_color = palette.role.border_default
  beautiful.notification_border_width = 0
  beautiful.notification_font         = palette.fonts.ui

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

  local cfg = config.notifications or {}
  local rules = cfg.rules or {}
  local tpl = (cfg.template or {})[palette.skin]
  template = tpl and guard.wrap(tpl, "notifications.template." .. palette.skin, { title = "vimado · notifications" })

  if compat.objects() then
    -- the rules apply before naughty decides to show the toast at all. Not
    -- request::preset: a handler there turns naughty's own preset choice off
    if #rules > 0 then
      naughty.connect_signal("new", function(n, args)
        local r = nrules.match(rules, { app = n.app_name, title = n.title,
          urgency = nrules.urgency(n.urgency or args and args.urgency) })
        if not r then return end
        if r.ignore then n.ignore = true return end
        local t = r.timeout or r.preset and naughty.config.presets[r.preset].timeout
        if t then n.timeout = t end
        rules_of[n] = r
      end)
    end
    -- the box's column: as wide as the toast with its frame and shadow
    beautiful.notification_width   = WIDTH + EXTRA
    beautiful.notification_padding = naughty.config.padding
    beautiful.notification_spacing = naughty.config.spacing
    naughty.connect_signal("request::display", display)
    if compat.somewm then screen.connect_signal("property::workarea", inset) end
  else
    screen.connect_signal("property::workarea", follow)
    local notify = naughty.notify
    naughty.notify = function(args)
      local r = nrules.match(rules, { app = args.appname, title = args.title, urgency = urgency_of(args) })
      if r and r.ignore then return nil end
      args = ruled(args, r)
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
-- done(state) is optional. On awesome's git build the name is taken later in
-- startup, so an unknown answer is asked again a few times, quietly (#588);
-- attempt counts those retries.
function N.check_owner(done, attempt)
  attempt = attempt or 0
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
    local delay = compat.git and owner.retry_delay(owner_state, attempt)
    if delay then
      gears.timer.start_new(delay, function() N.check_owner(done, attempt + 1) return false end)
      return
    end
    local msg = owner.describe(owner_state, warn)
    if msg then
      gears.debug.print_warning("vimado.notifications: " .. msg)
      compat.notify{ preset = naughty.config.presets.critical,
        title = T("t_notifications"), text = msg }
    elseif owner_state.status == "unknown" and warn ~= false then
      unknown(owner_state.error)
    end
    if done then done(N.owner_state()) end
  end)
  if type(err) == "string" then
    owner_state = { status = "unknown", error = err, no_busctl = true }
    if config.warn_notify_owner ~= false then unknown(err) end
    if done then done(N.owner_state()) end
  end
end

return N
