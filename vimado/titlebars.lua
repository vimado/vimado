-- vimado/titlebars.lua — client titlebars (design Client, #321, #522). Both
-- skins draw one bar, the head: the property glyphs (vimado/clientprops.lua,
-- master first) on the left, the client title centred over the whole bar.
-- `titlebar.foot` adds a foot with class · layout, and the glyphs move there;
-- it never repeats the title. What they draw comes from the pure
-- vimado/clientbar.lua; a bar repaints only when its key changes.
--   manga: ink bar, uppercase title, – □ × controls (close in the live ink);
--          a paper foot under a 2px ink rule, tracked caps.
--   nahui: 22px surface-0 bar, a 5px focus dot, the glyphs as 11px line
--          pictograms, the title, the Mod+N tag key, no buttons; an 18px
--          surface-0 foot.
-- In zen mode (#331, design Zen) a client keeps one slim strip instead, at the
-- top or the bottom (`zen.titlebar`): TB.zen swaps the bars' widgets, and
-- vimado/init.lua's update_titlebar sizes them (vimado/zen.lua sizes).
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local ui = require("vimado.ui")
local clientbar = require("vimado.clientbar")
local master = require("vimado.master")
local lineicon = require("vimado.lineicon")
local pictograms = require("vimado.pictograms")
local markbubble = require("vimado.markbubble")
local density = require("vimado.density")
local compat = require("vimado.compat")
local draw = require("vimado.draw")
local hold = require("vimado.hold")
local insetmat = require("vimado.insetmat")

local TB = {}

-- client -> fn(is_master, layout): repaints its bars when what they draw changed
local arranged = setmetatable({}, { __mode = "k" })
-- client -> { top, bottom } wibox.drawables, for vimado_widget_tree: asking
-- awful.titlebar again would re-apply the size
TB.drawables = setmetatable({}, { __mode = "k" })
-- client -> fn(on, side): swaps its bars between the skin's and the zen strip
local zen_swap = setmetatable({}, { __mode = "k" })
-- c -> { size = { top, bottom }, place = fn(parts) }: the bars' own sizes and
-- how the head, foot and mat strips share each titlebar (#712)
local slots = setmetatable({}, { __mode = "k" })

local function span(color, text)
  return "<span foreground='" .. color .. "'>" .. ui.esc(text) .. "</span>"
end

-- long press on (#575): the move starts once the pointer leaves the slop, a
-- still hold resizes (button 3's drag); off, button 1 moves at once
local function drag_buttons(c)
  local b1
  if hold.on() then
    b1 = hold.button(function() c:emit_signal("request::activate", "titlebar", { raise = true }) end,
      function() awful.mouse.client.resize(c) end,
      { now = true, drag = function() awful.mouse.client.move(c) end })
  else
    b1 = awful.button({}, 1, function()
      c:emit_signal("request::activate", "titlebar", { raise = true })
      awful.mouse.client.move(c)
    end)
  end
  return gears.table.join(
    b1,
    awful.button({}, 3, function()
      c:emit_signal("request::activate", "titlebar", { raise = true })
      awful.mouse.client.resize(c)
    end))
end

-- [left] title [right] (vimado/draw's centred): a drag filler under all but
-- `right` takes the bar's clicks, so a control's click never also starts a move.
local function centred(left, title, right, gap, drag)
  local function filler()
    -- an empty background gets no events
    return wibox.widget{ wibox.widget.textbox(), buttons = drag, widget = wibox.container.background }
  end
  return draw.centred{ left = left, title = title, right = right, gap = gap, under = filler,
    name = "vimado.centred" }
end

-- the title: one line, ellipsized; forced_height keeps it from wrapping
local function title_box(font)
  local tb = wibox.widget{ font = font, ellipsize = "end", wrap = "char", [compat.ALIGN] = "center",
    forced_height = palette.px(14), widget = wibox.widget.textbox }
  -- a window title: vimado_widget_tree withholds it without the MCP private tier
  rawset(tb, "vimado_private", true)
  return tb
end

-- .window-ctl .ctl: 22x18, paper on ink; hover inverts, close is accent.
-- At least hit_min wide: a touch target (#471)
local function ctl(symbol, danger, action)
  local tb = wibox.widget{ font = palette.fonts.mono, [compat.ALIGN] = "center", valign = "center",
    widget = wibox.widget.textbox }
  local bgw = wibox.widget{ tb, forced_width = math.max(palette.px(22), palette.metrics.hit_min),
    widget = wibox.container.background }
  local hot = false
  local function paint(h)
    hot = h
    local accent = ink.current().color
    local fg = danger and (h and palette.paper or accent) or (h and palette.ink or palette.role.ctl_fg)
    bgw.bg = h and (danger and accent or palette.paper) or nil
    tb.markup = span(fg, symbol)
  end
  bgw:connect_signal("mouse::enter", function() paint(true) end)
  bgw:connect_signal("mouse::leave", function() paint(false) end)
  bgw:buttons(gears.table.join(awful.button({}, 1, action)))
  paint(false)
  return bgw, function() paint(hot) end
end

-- ── property glyphs ─────────────────────────────────────────────────────────

local function prop_widget(e, color)
  if e.glyph then
    return wibox.widget{ markup = span(color, e.glyph), font = palette.fonts.mono_sm,
      widget = wibox.widget.textbox }
  end
  return wibox.widget{ lineicon.new(e.icon, color), valign = "center", widget = wibox.container.place }
end

local function prop_row()
  return wibox.widget{ spacing = palette.dpx(5), layout = wibox.layout.fixed.horizontal }
end

-- fill a prop_row: master in `accent`, agent in `agent`, the rest `secondary`
local function set_props(row, props, accent, agent, secondary)
  row:reset()
  for _, e in ipairs(props) do
    row:add(prop_widget(e, e.ink == "accent" and accent or e.ink == "agent" and agent or secondary))
  end
end

-- ── heads ───────────────────────────────────────────────────────────────────
-- Each returns the bar's widget, its paint(head, focused, accent) (head: a
-- clientbar.head()) and its height: at least hit_min, as the bar is the
-- drag handle and manga's buttons are as tall as it (#471).

-- manga: ink bar, the glyphs, the title in uppercase tracked mono, – □ × on
-- the right
local function manga_top(c, drag)
  local role = palette.role
  local title = title_box(palette.fonts.mono_sm)
  local min, rmin = ctl("–", false, function() c.minimized = true end)
  local max, rmax = ctl("□", false, function() c.maximized = not c.maximized; c:raise() end)
  local close, rclose = ctl("×", true, function() require("vimado.freezer").close(c) end)
  local props = prop_row()
  local bar
  local function paint(h, focused)
    local fg = focused and role.titlebar_fg_focus or role.titlebar_fg
    -- untracked: pango's letter_spacing is missing from the measured width,
    -- so a tracked title would ellipsize early
    title.markup = span(fg, h.title:upper())
    rmin(); rmax(); rclose()
    -- one ink for all: accent and agent miss 3:1 on the unfocused ink bar
    set_props(props, h.props, role.ctl_fg, role.ctl_fg, role.ctl_fg)
    bar:relayout(c.screen)
  end
  local right = wibox.widget{ min, max, close,
    { right = palette.dpx(6), widget = wibox.container.margin },
    layout = wibox.layout.fixed.horizontal }
  local left = wibox.widget{ props, left = palette.dpx(12), widget = wibox.container.margin }
  bar = centred(left, title, right, palette.dpx(10), drag)
  return bar, paint, math.max(palette.px(26), palette.metrics.hit_min)
end

-- .wm-titlebar text is weight-ui 500; only JetBrains Mono Regular is vendored,
-- so this needs a system Medium face (as the nahui bar's app name does)
local function medium(color, text)
  return "<span font_weight='500'>" .. span(color, text) .. "</span>"
end

-- .wm-title-dot: 5px round, accent on the focused client, fg-4 otherwise
local function nahui_dot()
  local dot = draw.dot{ size = palette.px(5), color = palette.role.fg_4 }
  return wibox.widget{ dot, valign = "center", widget = wibox.container.place }, dot
end

-- nahui: 5px focus dot, the glyphs, the title, the letter mark (#164) and the Mod+N tag
-- key; no buttons (the WM is keyboard-driven); a 1px border-subtle rule under it
local function nahui_top(c, drag)
  local role = palette.role
  local dot_slot, dot = nahui_dot()
  -- the gap to the dot is the row's own margin: a layout's spacing would
  -- stay for an empty row, and the slot must take no width then
  local props = prop_row()
  local slot = wibox.widget{ props, widget = wibox.container.margin }
  local title = title_box(palette.fonts.shell_sm)
  local key = wibox.widget{ font = palette.fonts.shell_xs, widget = wibox.widget.textbox }
  -- .wm-title-key: the client's tag key (Mod+N), none when it has no tag
  -- letter mark (#164): nahui has no tasklist to carry it
  local mark = wibox.widget(markbubble.template())
  local left = wibox.widget{ dot_slot, slot, layout = wibox.layout.fixed.horizontal }
  local bar = centred(left, title, wibox.widget{
      mark, { key, valign = "center", widget = wibox.container.place },
      spacing = palette.dpx(8), layout = wibox.layout.fixed.horizontal,
    }, palette.dpx(10), drag)
  -- the key and mark widen the right side: the title's room follows
  local function set_key()
    local t = c.first_tag
    key.visible = t ~= nil
    key.markup = t and medium(role.fg_3, "Mod+" .. t.index) or ""
    bar:relayout(c.screen)
  end
  local function set_mark() markbubble.set(mark, c.vimado_mark); bar:relayout(c.screen) end
  set_key(); set_mark()
  c:connect_signal("property::vimado_mark", set_mark)
  c:connect_signal("tagged", set_key)
  c:connect_signal("untagged", set_key)
  local function paint(h, focused, accent)
    dot.color = focused and role.accent or role.fg_4
    title.markup = medium(focused and role.titlebar_fg_focus or role.titlebar_fg, h.title)
    set_props(props, h.props, accent, role.agent, role.ctl_fg)
    slot.left = #h.props > 0 and palette.dpx(10) or 0
    bar:relayout(c.screen)
  end
  local w = wibox.widget{
    {
      bar,
      left = palette.dpx(10), right = palette.dpx(6), widget = wibox.container.margin,
    },
    bottom = palette.dpx(1), color = role.border_subtle, widget = wibox.container.margin,
  }
  return w, paint, math.max(palette.px(22), palette.metrics.hit_min)
end

-- ── foot (opt-in) ───────────────────────────────────────────────────────────
-- .wm-client-foot: class · layout glyph + label on the left, the property
-- glyphs on the right. manga: paper under a 2px ink rule, tracked caps;
-- nahui: surface-0 under a 1px border-subtle rule, 11px line pictograms.

-- returns the foot's widget, its paint(foot, focused, accent) (foot: a
-- clientbar.foot()), its height and its background
local function foot_bar(drag)
  local role = palette.role
  local manga = palette.skin == "manga"
  local font = manga and palette.fonts.mono_xs or palette.fonts.shell_xs
  local text = wibox.widget{ font = font, widget = wibox.widget.textbox }
  local label = wibox.widget{ font = font, widget = wibox.widget.textbox }
  -- the layout glyph slot: manga's text glyph, nahui the switcher's pictogram
  local glyph = manga and wibox.widget{ font = font, widget = wibox.widget.textbox }
    or ui.pictogram(palette.px(11), 2)
  local props = prop_row()
  -- manga: tracked caps (set_caps widens the box for the trailing spacing)
  local function set(tb, markup)
    if manga then ui.set_caps(tb, markup, 820) else tb.markup = markup end
  end
  local function caps(s) return manga and s:upper() or s end

  local function paint(m, focused, accent)
    set(text, span(focused and role.fg_1 or role.fg_2, caps(m.class)) .. " " .. span(role.fg_4, "·"))
    set(label, span(role.fg_3, caps(m.layout.label)))
    if manga then
      glyph.markup = span(role.fg_3, m.layout.glyph)
    else
      glyph.color, glyph.shapes = role.fg_3, pictograms.shapes[m.layout.name] or {}
    end
    set_props(props, m.props, accent, role.agent, role.fg_3)
  end

  local holder = wibox.widget{
    {
      {
        {
          text,
          { glyph, valign = "center", widget = wibox.container.place },
          label,
          spacing = palette.dpx(manga and 6 or 4),
          layout = wibox.layout.fixed.horizontal,
        },
        nil,
        props,
        layout = wibox.layout.align.horizontal,
      },
      left = palette.dpx(10), right = palette.dpx(10), widget = wibox.container.margin,
    },
    top = manga and palette.dpx(2) or palette.dpx(1), color = manga and palette.ink or role.border_subtle,
    buttons = drag, widget = wibox.container.margin,
  }
  return holder, paint, manga and palette.px(20) or palette.px(18), manga and palette.paper or role.surface_0
end

-- ── zen strip ───────────────────────────────────────────────────────────────
-- .wm-zen-strip: the title centred in 9px chrome type on the titlebar
-- colours, so focus still reads; no dot, controls, key or glyphs. manga
-- keeps its uppercase (untracked, as its top bar: tracking ellipsizes early).
local function zen_strip(c, drag)
  local role = palette.role
  local manga = palette.skin == "manga"
  -- 9px: nahui's strip role (JetBrains Mono Medium); manga's mono has no 9px step, so 0.9 of its 10px
  local title = title_box(manga and density.scale_font(palette.fonts.mono_xs, 0.9) or palette.fonts.strip)
  title.forced_height, title.valign = palette.px(config.zen.size), "center"
  local w = wibox.widget{
    { title, left = palette.dpx(6), right = palette.dpx(6), widget = wibox.container.margin },
    buttons = drag, widget = wibox.container.background }
  local function paint()
    local f = c == client.focus
    w.bg = f and role.titlebar_bg_focus or role.titlebar_bg
    local name = c.name or ""
    title.markup = span(f and role.titlebar_fg_focus or role.titlebar_fg, manga and name:upper() or name)
  end
  return w, paint
end

-- the tiled master: awful.client.getmaster is the first *visible* client,
-- which may be a floating one (then no tiled client would get the glyph)
local function master_of(s) return master.pick(awful.client.tiled(s)) end

-- repaint the bars of the clients in view on s whose key changed: the master
-- and layout are per screen, so they are looked up once per pass, not per
-- client. A client out of view keeps its last paint: it can't be the tiled
-- master there, and the arrange that shows it refreshes it.
local function refresh(s)
  local master = master_of(s)
  local layout = awful.layout.get(s)
  for c, fn in pairs(arranged) do
    if c.valid and c.screen == s and c:isvisible() then fn(c == master, layout) end
  end
end

-- what the bars draw that no arrange pass announces
local SIGNALS = { "focus", "unfocus", "property::name", "property::class", "property::sticky",
  "property::ontop", "property::maximized", "property::fullscreen", "property::marked",
  "property::vimado_frozen", "property::vimado_scratch", "property::vimado_agent", "property::vimado_docked" }

function TB.setup()
  local head_shown, foot_shown = clientbar.split(config.titlebar)
  local has_bottom = #clientbar.positions(config.titlebar.foot, config.zen.titlebar) > 1
  local top_for = palette.skin == "nahui" and nahui_top or manga_top
  client.connect_signal("request::titlebars", function(c)
    -- once per client (#676): a new client's first property::screen runs
    -- vimado/init.lua's update_titlebar, whose awful.titlebar.show requests the
    -- bars, and awful.rules (titlebars_enabled) requests them again on manage.
    -- A rebuild cost a second build per spawn and left the first one's
    -- handlers painting widgets no bar showed.
    if TB.drawables[c] then return end
    TB.drawables[c] = {}
    local role = palette.role
    local drag = drag_buttons(c)
    local top_widget, paint_top, size = top_for(c, drag)
    local foot_widget, paint_foot, foot_size, foot_bg
    if foot_shown then foot_widget, paint_foot, foot_size, foot_bg = foot_bar(drag) end

    -- the last arrange pass's master and layout: only a pass changes them
    local is_master, layout = false, awful.layout.get(c.screen)
    local head_key, foot_key
    local function paint()
      local focused, accent = c == client.focus, ink.current().color
      local h = clientbar.head(c, is_master, palette.skin, head_shown)
      local k = clientbar.head_key(h, focused, accent)
      if k ~= head_key then
        head_key = k
        paint_top(h, focused, accent)
      end
      if not paint_foot then return end
      local f = clientbar.foot(c, is_master, layout.name, palette.skin, foot_shown)
      k = clientbar.key(f, focused, accent)
      if k ~= foot_key then
        foot_key = k
        paint_foot(f, focused, accent)
      end
    end
    paint()
    -- a client out of view repaints nothing (a tag switch unfocuses the one it
    -- hides): the arrange that shows it paints, and flushes the held redraws
    local function shown() return c.valid and c:isvisible() end
    local flushes = {}
    arranged[c] = function(m, l)
      is_master, layout = m, l
      paint()
      for _, flush in ipairs(flushes) do flush() end
    end
    local mats = insetmat.frames() and {} or nil
    local function on_change()
      if not shown() then return end
      paint()
      -- only a framed (#733) or matted (#712) client's strips draw anything: a
      -- plain one pays nothing on focus or a tag switch; losing either goes
      -- through update_titlebar -> place(), which repaints them once
      if mats and (insetmat.framed(c) or insetmat.applies(c)) then
        for _, m in pairs(mats) do m:redraw() end
      end
    end
    -- focus repaints a framed mat client's mats through insetmat's refocus ->
    -- apply -> place(), after the delayed settle; rastering them here too is a
    -- pass with the new focus flag but the old titlebar sizes (#812)
    local function on_focus()
      if not shown() then return end
      paint()
      if mats and (insetmat.framed(c) ~= insetmat.applies(c)) then
        for _, m in pairs(mats) do m:redraw() end
      end
    end
    for _, sig in ipairs(SIGNALS) do
      c:connect_signal(sig, (sig == "focus" or sig == "unfocus") and on_focus or on_change)
    end
    -- manga's close control and the master glyph follow the line's ink
    ink.subscribe(on_change)
    -- by hand, not by the weak keys: these values reach c, and LuaJIT has no
    -- ephemeron tables, so it would keep every closed client (#454)
    c:connect_signal(compat.signal("unmanage"), function()
      ink.unsubscribe(on_change)
      arranged[c], zen_swap[c], TB.drawables[c], slots[c] = nil, nil, nil, nil
    end)

    local top = awful.titlebar(c, { size = size, bg_focus = role.titlebar_bg_focus, bg_normal = role.titlebar_bg,
      fg_focus = role.titlebar_fg_focus, fg_normal = role.titlebar_fg })
    TB.drawables[c].top = top
    flushes[1] = compat.defer_draw(top, shown)
    compat.ignore_wallpaper(top)
    local top_slot = wibox.container.margin(top_widget)
    -- insets (#712), layers (#733): the head over the frame's strip, inside
    -- its border and lift (the margins), the title rule and dog-ear over it;
    -- each sized by place()
    local top_box, foot_box, top_in, foot_in
    if mats then
      top_box = wibox.container.constraint(top_slot, "exact", nil, size)
      top_in = wibox.container.margin(wibox.layout.fixed.vertical(top_box))
      mats.top = insetmat.strip(c, "top")
      mats.over = insetmat.strip(c, "top", true)
      top:setup{ mats.top, top_in, mats.over, layout = wibox.layout.stack }
    else
      top:setup{ top_slot, layout = wibox.layout.flex.horizontal }
    end

    -- without a foot the bottom bar is there for zen's strip (or the mat) only: size 0
    local foot_slot
    if has_bottom or mats then
      local bottom_bg = mats and (foot_bg or role.bg) or foot_bg
      local bottom = awful.titlebar(c, { position = "bottom", size = foot_size or 0,
        bg_focus = bottom_bg, bg_normal = bottom_bg })
      TB.drawables[c].bottom = bottom
      flushes[2] = compat.defer_draw(bottom, shown)
      compat.ignore_wallpaper(bottom)
      if has_bottom then foot_slot = wibox.container.margin(foot_widget) end
      if mats then
        mats.bottom = insetmat.strip(c, "bottom")
        foot_box = foot_slot and wibox.container.constraint(foot_slot, "exact", nil, foot_size or 0)
        foot_in = wibox.container.margin(wibox.layout.align.vertical(nil, nil, foot_box))
        bottom:setup{ mats.bottom, foot_in, layout = wibox.layout.stack }
      else
        bottom:setup{ foot_slot, layout = wibox.layout.flex.horizontal }
      end
    end
    if mats then
      for i, side in ipairs({ "left", "right" }) do
        local bar = awful.titlebar(c, { position = side, size = 0, bg_focus = role.bg, bg_normal = role.bg })
        TB.drawables[c][side] = bar
        flushes[2 + i] = compat.defer_draw(bar, shown)
        compat.ignore_wallpaper(bar)
        mats[side] = insetmat.strip(c, side)
        bar:setup{ mats[side], layout = wibox.layout.flex.horizontal }
      end
    end
    slots[c] = { size = { top = size, bottom = foot_size or 0 }, place = function(parts)
      if not mats then return end
      top_box.visible, top_box.height = parts.top.bar > 0, parts.top.bar
      top_in.left, top_in.right, top_in.top = parts.left.edge, parts.right.edge, parts.top.edge
      if foot_box then foot_box.visible, foot_box.height = parts.bottom.bar > 0, parts.bottom.bar end
      foot_in.left, foot_in.right, foot_in.bottom = parts.left.edge, parts.right.edge, parts.bottom.edge
      -- somewm: the strips raster at their new sizes (draw.canvas); 4.3 repaints
      -- them, as the frame may change at an unchanged size (#733)
      for _, m in pairs(mats) do
        if compat.somewm then m:relayout() else m:redraw() end
      end
    end }

    -- zen: the strip takes the side's slot; the other bar is sized 0
    local strip, paint_strip = zen_strip(c, drag)
    for _, sig in ipairs{ "focus", "unfocus", "property::name" } do c:connect_signal(sig, paint_strip) end
    zen_swap[c] = function(on, side)
      if on then paint_strip() end
      top_slot.widget = (on and side == "top") and strip or top_widget
      if foot_slot then foot_slot.widget = (on and side == "bottom") and strip or foot_widget end
    end
    refresh(c.screen)
  end)

  -- master and layout change with arrange (swap, close, layout switch, float)
  awful.screen.connect_for_each_screen(function(s)
    s:connect_signal("arrange", function() refresh(s) end)
  end)
end

-- c's head and foot sizes as built ({ top, bottom }; 0: no foot), or nil
-- before its titlebars are
function TB.bar_sizes(c) return slots[c] and slots[c].size end

-- share c's titlebars between its bars and the mat (vimado/inset.lua sizes)
function TB.place(c, parts)
  if slots[c] then slots[c].place(parts) end
end

-- show c's zen strip on `side` ("top" | "bottom"), or its skin's bars again
function TB.zen(c, on, side)
  local swap = zen_swap[c]
  if swap then swap(on, side) end
end

return TB
