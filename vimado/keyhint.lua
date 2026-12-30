-- vimado/keyhint.lua — bottom-centre key hint strip (components/Keyhint): five
-- `Mod + key  action` spans on an ink bar, shown only while no client on the
-- screen has focus. Off unless config.keyhint. The labels are read from the
-- real keymap (awful.key.hotkeys), so a rebinding shows up here.
-- While a modal mode holds (vimado::modal, vimado/modes.lua) the strip shows that
-- mode's labelled keys, or the open sub-state's (vimado/modehint.lua), whether
-- or not a client has focus, on the focused screen only (#162): every key,
-- wrapped into centred rows that grow upward, ending in esc and ? help (#329).
-- keyhint = { show = "timeout" | "key" } (#220) draws the panel instead:
-- every labelled key of the mode or sub-state, in columns, after a which-key
-- timeout or on the hint key (vimado/modes.lua reserves it and signals
-- vimado::keyhint); no strip outside a mode then.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local compat = require("vimado.compat")
local config = require("vimado.config")
local ui = require("vimado.ui")
local capscache = require("vimado.capscache")
local menus = require("vimado.menus")
local modehint = require("vimado.modehint")

local contrast = require("vimado.contrast")

local K = {}

-- the strip's and panel's colours per skin. manga: the ink bar. nahui
-- (components/Keyhint): the bar's ground, wibar_fg keys, 1px border_default,
-- 4px corner. The card's labels (task_fg_minimized, ~2:1) fail 4.5:1: labels
-- take fg_2 instead (>= 5.6:1 on wibar_bg in every nahui theme), separators fg_3.
-- flash / flash_fg: a tapped item while the finger is down (#465), the
-- Keyboard card's pressed key: manga inverted, nahui accent-soft under fg-1
local function look()
  if palette.skin ~= "nahui" then
    return { bg = palette.ink, key = palette.paper, label = palette.ink_4, sep = palette.ink_4,
             flash = palette.paper, flash_fg = palette.ink }
  end
  local role = palette.role
  return { bg = role.wibar_bg, fg = role.wibar_fg, key = role.wibar_fg, label = role.fg_2, sep = role.fg_3,
           flash = role.accent_soft, flash_fg = role.fg_1,
           border = role.border_default, rule = role.border_default,
           shape = function(cr, w, h) gears.shape.rounded_rect(cr, w, h, palette.dpx(4)) end }
end

-- the accent where it reads on the ground (4.5:1), else the key ink: a tag's ink
-- can be dim on a light strip (nahui-paper accent is 3.5:1)
local function accent_on(L, accent)
  if L.border and (contrast.ratio(accent, L.bg) or 0) < 4.5 then return L.key end
  return accent
end


-- keymap description -> label shown next to the key
-- (ADR 0016: each is mod + its normal-mode key)
local HINTS = {
  { "terminal",           "terminal" },
  { "launcher",           "launcher" },
  { "command palette",    "palette" },
  { "next layout",        "layout" },
  { "window keys",        "window" },
}

local function lookup(description)
  for _, hk in ipairs(compat.hotkeys()) do
    if hk.description == description then return hk end
  end
end

-- "Mod4" is the config's modkey, shown as Mod; other modifiers keep their name
local function key_label(hk)
  local parts = {}
  local mods, key = menus.typed(hk.mod, hk.key)
  for _, m in ipairs(mods) do parts[#parts + 1] = m == config.modkey and "Mod" or m end
  parts[#parts + 1] = menus.keycap(key)
  return parts
end

local function span(col, text) return "<span foreground='" .. col .. "'>" .. ui.esc(text) .. "</span>" end

-- a tapped item, flashed: one ground under the whole item, one ink over it
local function flashed(L, text)
  return "<span background='" .. L.flash .. "' foreground='" .. L.flash_fg .. "'>" .. ui.esc(text) .. "</span>"
end

-- the idle strip's spans and their taps (the hotkey's own press, #465):
-- { { markup, flash, act }, ... }
local function idle_spans(accent, L)
  accent = accent_on(L, accent)
  local out = {}
  for _, h in ipairs(HINTS) do
    local hk = lookup(h[1])
    if hk then
      local keys, plain = {}, key_label(hk)
      for i, p in ipairs(plain) do keys[i] = span((p == "Mod") and accent or L.key, p) end
      out[#out + 1] = {
        markup = table.concat(keys, span(L.sep, "+")) .. "  " .. span(L.label, h[2]),
        flash = flashed(L, table.concat(plain, "+") .. "  " .. h[2]),
        act = hk.press and function() hk.press() end,
      }
    end
  end
  return out
end

-- a modehint strip's spans: the head (accent, no tap), then every item, its
-- tap the item's key fed to the running mode (#465; none for a pattern)
local function mode_spans(strip, accent, L, mode)
  local out = {}
  accent = accent_on(L, accent)
  if strip.head then
    out[1] = { markup = span(accent, strip.head.key) .. "  " .. span(L.label, strip.head.label or "") }
  end
  for _, it in ipairs(strip.items) do
    local press = it.press
    out[#out + 1] = { markup = span(L.key, it.key) .. "  " .. span(L.label, it.label),
      flash = press and flashed(L, it.key .. "  " .. it.label),
      act = press and function() require("vimado.modes").press(press, mode) end }
  end
  return out
end

-- spans wrapped into rows no wider than room (#329; nil: one row), measured
-- with probe. Widths are memoized per (font, dpi, markup) like ui.set_caps
-- (#581): the strip repaints on every mode enter and key with the same spans.
-- -> the laid-out strip { spans, widths, sep, rows }, for paint and hit (#465)
local widths_memo = capscache.new()
local function wrapped(spans, room, probe, s, L)
  local sep = span(L.sep, "   ·   ")
  local function width(m)
    local key = capscache.key(probe.font, s and s.dpi, 0, m)
    local w = widths_memo.get(key)
    if w then return w end
    probe.markup = m
    w = compat.preferred_size(probe, s)
    widths_memo.put(key, w)
    return w
  end
  local widths = {}
  for i, sp in ipairs(spans) do widths[i] = width(sp.markup) end
  local sep_w = width(sep)
  local rows = room and modehint.wrap(widths, sep_w, room) or { { 1, #spans } }
  return { spans = spans, widths = widths, sep = sep, sep_w = sep_w, rows = rows }
end

-- the laid-out strip's markup, item `lit` flashed -> markup, line count
local function strip_markup(st, lit)
  local lines = {}
  for i, r in ipairs(st.rows) do
    local parts = {}
    for j = r[1], r[2] do
      local sp = st.spans[j]
      parts[#parts + 1] = (j == lit and sp.flash) or sp.markup
    end
    lines[i] = table.concat(parts, st.sep)
  end
  return table.concat(lines, "\n"), math.max(1, #lines)
end

-- no client of s holds focus (client.focus may sit on another screen)
local function empty(s)
  local c = client.focus
  return not (c and c.screen == s)
end

-- the panel (#220): every labelled key of the running mode, in columns
local function panel_setup(s)
  local kh = config.keyhint
  local font = palette.fonts.mono_sm
  local head = wibox.widget{ font = font, widget = wibox.widget.textbox }
  local cols = wibox.layout.fixed.horizontal()
  cols.spacing = palette.px(22)
  -- nahui: a hairline under the head (.head border-bottom), 4px of air above it
  local L = look()
  local head_row = head
  if L.rule then
    head_row = wibox.widget{
      { head, bottom = palette.px(4), widget = wibox.container.margin },
      bottom = palette.dpx(1), color = L.rule, widget = wibox.container.margin,
    }
  end
  local body = wibox.widget{ head_row, cols, spacing = palette.px(6), layout = wibox.layout.fixed.vertical }
  local box = wibox{
    screen = s, visible = false, ontop = true, type = "dock", bg = L.bg, fg = L.key,
    shape = L.shape, border_width = L.border and palette.dpx(1) or 0, border_color = L.border,
    widget = wibox.widget{ body, left = modehint.margin(palette.px), right = modehint.margin(palette.px),
                           top = palette.px(8), bottom = palette.px(8), widget = wibox.container.margin },
  }
  local mode, shown, timer = nil, false, nil

  -- a column: its keys and its labels side by side, top-aligned (the chrome
  -- font is quasi-proportional: spaces can't line the labels up)
  local gutter = palette.px(8)
  local function column(col)
    local function tb() return wibox.widget{ font = font, valign = "top", widget = wibox.widget.textbox } end
    local kt, lt = tb(), tb()
    -- line `lit` flashed while a tap holds it (#465)
    local function fill(lit)
      local keys, labels = {}, {}
      for i, it in ipairs(col) do
        local on = i == lit
        keys[i] = on and flashed(L, it.key) or span(L.key, it.key)
        labels[i] = on and flashed(L, it.label) or span(L.label, it.label)
      end
      kt.markup, lt.markup = table.concat(keys, "\n"), table.concat(labels, "\n")
    end
    fill()
    local w = wibox.widget{ kt, lt, spacing = gutter, layout = wibox.layout.fixed.horizontal }
    local lit
    local function line(y, geo)
      local i = modehint.line_at(y, geo and geo.height or 0, #col)
      return i and col[i].press and i or nil
    end
    w:connect_signal("button::press", function(_, _, y, button, _, geo)
      if button ~= 1 then return end
      lit = line(y, geo)
      if lit then fill(lit) end
    end)
    w:connect_signal("button::release", function(_, _, y, button, _, geo)
      if button ~= 1 or not lit then return end
      local i = lit
      lit = nil
      fill()
      if line(y, geo) == i then require("vimado.modes").press(col[i].press, mode and mode.mode) end
    end)
    return w
  end
  local function paint()
    local strip = modehint.strip(mode)
    if not strip then return false end
    local accent = ink.current().color
    head_row.visible = strip.head ~= nil
    if strip.head then
      head.markup = span(accent_on(L, accent), strip.head.key) .. "  " .. span(L.label, strip.head.label or "")
    end
    -- the widest key and label decide how many columns the work area takes
    local wa = s.workarea
    local room = modehint.room(wa.width, palette.metrics.gap_outer, palette.px)
    local colw = compat.fit({ screen = s, dpi = s.dpi }, column(strip.items), room, wa.height)
    local n = math.max(1, math.floor((room + cols.spacing) / (colw + cols.spacing)))
    local rows = modehint.rows_for(#strip.items, n)
    cols:reset()
    for _, col in ipairs(modehint.columns(strip.items, rows)) do cols:add(column(col)) end
    local w, h = compat.fit({ screen = s, dpi = s.dpi }, box.widget, room, wa.height)
    box.width, box.height = math.max(1, w), math.max(1, h)
    box.x = wa.x + math.floor((wa.width - box.width) / 2)
    box.y = wa.y + wa.height - box.height - palette.metrics.gap_outer
    return true
  end
  local function show(on)
    shown = on and mode ~= nil and s == awful.screen.focused() and paint()
    box.visible = shown and true or false
  end
  local function event(ev)
    if timer then timer:stop(); timer = nil end
    local on, arm = modehint.trigger(kh, shown, ev)
    show(on)
    if arm then
      timer = gears.timer.start_new(arm, function()
        timer = nil
        event("timeout")
        return false
      end)
    end
  end
  local function on_modal(ev, info)
    mode = ev ~= "exit" and info or nil
    event(ev)
  end
  local function on_key() event("key") end
  local function on_ink() if shown then paint() end end
  awesome.connect_signal("vimado::modal", on_modal)
  awesome.connect_signal("vimado::keyhint", on_key)
  ink.subscribe(on_ink)
  s:connect_signal("removed", function()
    if timer then timer:stop() end
    awesome.disconnect_signal("vimado::modal", on_modal)
    awesome.disconnect_signal("vimado::keyhint", on_key)
    ink.unsubscribe(on_ink)
    box.visible = false
  end)
  return box
end

function K.setup(s)
  if modehint.panel(config.keyhint) then return panel_setup(s) end
  local tb = wibox.widget{ font = palette.fonts.mono_sm, [compat.ALIGN] = "center", widget = wibox.widget.textbox }
  local probe = wibox.widget{ font = palette.fonts.mono_sm, widget = wibox.widget.textbox }
  local rows = 1
  local bar = wibox{
    screen = s, visible = false, ontop = true, type = "dock",
    bg = look().bg, fg = look().key, height = palette.metrics.wibar_height,
    shape = look().shape, border_width = look().border and palette.dpx(1) or 0, border_color = look().border,
    widget = wibox.widget{ tb, left = modehint.margin(palette.px), right = modehint.margin(palette.px),
                           widget = wibox.container.margin },
  }

  local function place()
    local wa = s.workarea  -- already clear of the gutter (left column / bottom row)
    local w, h = compat.preferred_size(tb, s)
    w = modehint.outer_width(w, palette.px)
    bar.width = w
    -- one row keeps the bar's height; more rows add their text height (#329)
    bar.height = palette.metrics.wibar_height + math.ceil(h * (rows - 1) / rows)
    bar.x = wa.x + math.floor((wa.width - w) / 2)
    bar.y = wa.y + wa.height - bar.height - palette.metrics.gap_outer
  end
  local mode  -- the running mode's info while one holds (vimado::modal), else nil
  local function in_mode() return mode ~= nil and s == awful.screen.focused() end
  -- the laid-out spans (wrapped's), and the item held down by a tap (#465)
  local laid, lit

  local function paint()
    rows, lit = 1, nil
    laid = nil
    local L = look()
    if not in_mode() then
      laid = wrapped(idle_spans(ink.current().color, L), nil, probe, s, L)
    else
      local strip = modehint.strip(mode)
      if not strip then tb.markup = ""; return end
      local room = modehint.room(s.workarea.width, palette.metrics.gap_outer, palette.px)
      laid = wrapped(mode_spans(strip, ink.current().color, L, mode.mode), room, probe, s, L)
    end
    tb.markup, rows = strip_markup(laid)
  end

  -- a tap (#465): the item under the finger flashes; let go over it, it acts
  local function item_at(x, y)
    if not laid then return nil end
    local _, h = compat.preferred_size(tb, s)
    local i = modehint.hit(laid.widths, laid.sep_w, laid.rows, h / rows, modehint.inner_width(bar.width, palette.px),
      x - modehint.margin(palette.px), y - (bar.height - h) / 2)
    return i and laid.spans[i].act and i or nil
  end
  bar:connect_signal("button::press", function(_, x, y, button)
    if button ~= 1 then return end
    lit = item_at(x, y)
    if lit then tb.markup = strip_markup(laid, lit) end
  end)
  bar:connect_signal("button::release", function(_, x, y, button)
    if button ~= 1 or not lit then return end
    local i, sp = lit, laid.spans[lit]
    lit = nil
    tb.markup = strip_markup(laid)
    if item_at(x, y) == i then sp.act() end
  end)

  -- client.focus is nil for a moment mid tag switch: look once the dust settles
  local function refresh()
    gears.timer.delayed_call(function()
      if not s.valid then return end
      -- zen (#331) hides the idle strip; a mode's keys still show
      local show = in_mode() or (empty(s) and not require("vimado.zenmode").on(s))
      if show then paint(); place() end
      bar.visible = show
    end)
  end

  local function on_modal(event, info)
    mode = event ~= "exit" and info or nil
    refresh()
  end

  local function on_ink() if bar.visible then paint(); place() end end
  awesome.connect_signal("vimado::modal", on_modal)
  awesome.connect_signal("vimado::zen", refresh)

  client.connect_signal("focus", refresh)
  client.connect_signal("unfocus", refresh)
  client.connect_signal(compat.signal("unmanage"), refresh)
  s:connect_signal("tag::history::update", refresh)
  s:connect_signal("property::workarea", on_ink)
  ink.subscribe(on_ink)
  -- RandR can replace the screen object: a fresh setup() runs for the new one
  s:connect_signal("removed", function()
    client.disconnect_signal("focus", refresh)
    client.disconnect_signal("unfocus", refresh)
    client.disconnect_signal(compat.signal("unmanage"), refresh)
    ink.unsubscribe(on_ink)
    awesome.disconnect_signal("vimado::modal", on_modal)
    awesome.disconnect_signal("vimado::zen", refresh)
    bar.visible = false
  end)

  refresh()
  return bar
end

return K
