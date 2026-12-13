-- vimado/titlebars.lua — client titlebars (design Client, #321). Both skins draw
-- a top bar with the client title centred over the whole bar and a foot with
-- class · layout and the property glyphs (vimado/clientprops.lua, master
-- first); the foot never repeats the title. What they draw comes from the
-- pure vimado/clientbar.lua.
--   manga: ink bar, uppercase title, – □ × controls (close in the live ink);
--          a paper foot under a 2px ink rule, tracked caps.
--   nahui: 22px surface-0 bar, a 5px focus dot, the title, the Mod+N tag
--          key, no buttons; an 18px surface-0 foot, 11px line glyphs.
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

local TB = {}

-- client -> fn(is_master, layout): repaints its foot when what it draws changed
local arranged = setmetatable({}, { __mode = "k" })
-- client -> { top, bottom } wibox.drawables, for vimado_widget_tree: asking
-- awful.titlebar again would re-apply the size
TB.drawables = setmetatable({}, { __mode = "k" })
-- client -> fn(on, side): swaps its bars between the skin's and the zen strip
local zen_swap = setmetatable({}, { __mode = "k" })

local function span(color, text)
  return "<span foreground='" .. color .. "'>" .. ui.esc(text) .. "</span>"
end

local function drag_buttons(c)
  return gears.table.join(
    awful.button({}, 1, function()
      c:emit_signal("request::activate", "titlebar", { raise = true })
      awful.mouse.client.move(c)
    end),
    awful.button({}, 3, function()
      c:emit_signal("request::activate", "titlebar", { raise = true })
      awful.mouse.client.resize(c)
    end))
end

-- [left] title [right], the title centred over the whole bar (design
-- .wm-title-center) and cut to the room the wider group leaves. A drag
-- filler under everything but `right` takes the bar's clicks, so a
-- control's click never also starts a move.
local function centred(left, title, right, gap, drag)
  local filler = wibox.widget{ buttons = drag, widget = wibox.container.background }
  filler:set_widget(wibox.widget.textbox())  -- an empty background gets no events
  local w = wibox.widget.base.make_widget(nil, "vimado.centred")
  local base = wibox.widget.base
  function w:fit(_, width, height) return width, height end
  function w:layout(ctx, width, height)
    local lw = base.fit_widget(self, ctx, left, width, height)
    local rw = base.fit_widget(self, ctx, right, width, height)
    local tw, th = base.fit_widget(self, ctx, title, width, height)
    local x, cw = clientbar.center(width, lw, rw, tw, gap)
    return {
      base.place_widget_at(filler, 0, 0, math.max(0, width - rw), height),
      base.place_widget_at(left, 0, 0, lw, height),
      base.place_widget_at(title, x, math.floor((height - th) / 2), cw, th),
      base.place_widget_at(right, width - rw, 0, rw, height),
    }
  end
  function w:get_children() return { filler, left, title, right } end
  return w
end

-- the title: one line, ellipsized; forced_height keeps it from wrapping
local function title_box(font)
  local tb = wibox.widget{ font = font, ellipsize = "end", wrap = "char", align = "center",
    forced_height = palette.px(14), widget = wibox.widget.textbox }
  -- a window title: vimado_widget_tree withholds it without the MCP private tier
  rawset(tb, "vimado_private", true)
  return tb
end

-- .window-ctl .ctl: 22x18, paper on ink; hover inverts, close is accent
local function ctl(symbol, danger, action)
  local tb = wibox.widget{ font = palette.fonts.mono, align = "center", valign = "center",
    widget = wibox.widget.textbox }
  local bgw = wibox.widget{ tb, forced_width = palette.px(22), widget = wibox.container.background }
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

-- ── top bars ────────────────────────────────────────────────────────────────

-- manga: ink bar, the title in uppercase tracked mono, – □ × on the right.
-- Returns the bar's widget and its repaint (focus, name, ink).
local function manga_top(c, drag)
  local role = palette.role
  local title = title_box(palette.fonts.mono_sm)
  local min, rmin = ctl("–", false, function() c.minimized = true end)
  local max, rmax = ctl("□", false, function() c.maximized = not c.maximized; c:raise() end)
  local close, rclose = ctl("×", true, function() require("vimado.freezer").close(c) end)
  local function paint()
    local fg = c == client.focus and role.titlebar_fg_focus or role.titlebar_fg
    -- untracked: pango's letter_spacing is missing from the measured width,
    -- so a tracked title would ellipsize early
    title.markup = span(fg, (c.name or ""):upper())
    rmin(); rmax(); rclose()
  end
  local right = wibox.widget{ min, max, close,
    { right = palette.dpx(6), widget = wibox.container.margin },
    layout = wibox.layout.fixed.horizontal }
  local left = wibox.widget{ forced_width = palette.dpx(12), widget = wibox.container.margin }
  return centred(left, title, right, palette.dpx(10), drag), paint, palette.px(26)
end

-- .wm-titlebar text is weight-ui 500; only JetBrains Mono Regular is vendored,
-- so this needs a system Medium face (as the nahui bar's app name does)
local function medium(color, text)
  return "<span font_weight='500'>" .. span(color, text) .. "</span>"
end

-- .wm-title-dot: 5px round, accent on the focused client, fg-4 otherwise
local function nahui_dot()
  local d = palette.px(5)
  local dot = wibox.widget.base.make_widget()
  dot.color = palette.role.fg_4
  function dot:fit() return d, d end
  function dot:draw(_, cr, w, h)
    cr:set_source(gears.color(self.color))
    cr:arc(w / 2, h / 2, d / 2, 0, 2 * math.pi); cr:fill()
  end
  return wibox.widget{ dot, valign = "center", widget = wibox.container.place }, dot
end

-- nahui: 5px focus dot, the title, the letter mark (#164) and the Mod+N tag
-- key; no buttons (the WM is keyboard-driven); a 1px border-subtle rule under it
local function nahui_top(c, drag)
  local role = palette.role
  local dot_slot, dot = nahui_dot()
  local title = title_box(palette.fonts.shell_sm)
  local key = wibox.widget{ font = palette.fonts.shell_xs, widget = wibox.widget.textbox }
  -- .wm-title-key: the client's tag key (Mod+N), none when it has no tag
  local function set_key()
    local t = c.first_tag
    key.visible = t ~= nil
    key.markup = t and medium(role.fg_3, "Mod+" .. t.index) or ""
  end
  -- letter mark (#164): nahui has no tasklist to carry it
  local mark = wibox.widget(markbubble.template())
  local function set_mark() markbubble.set(mark, c.vimado_mark) end
  set_key(); set_mark()
  c:connect_signal("property::vimado_mark", set_mark)
  c:connect_signal("tagged", set_key)
  c:connect_signal("untagged", set_key)
  local function paint()
    local f = c == client.focus
    dot.color = f and role.accent or role.fg_4
    dot:emit_signal("widget::redraw_needed")
    title.markup = medium(f and role.titlebar_fg_focus or role.titlebar_fg, c.name or "")
  end
  local w = wibox.widget{
    {
      centred(dot_slot, title, wibox.widget{
          mark, { key, valign = "center", widget = wibox.container.place },
          spacing = palette.dpx(8), layout = wibox.layout.fixed.horizontal,
        }, palette.dpx(10), drag),
      left = palette.dpx(10), right = palette.dpx(6), widget = wibox.container.margin,
    },
    bottom = palette.dpx(1), color = role.border_subtle, widget = wibox.container.margin,
  }
  return w, paint, palette.px(22)
end

-- ── foot ────────────────────────────────────────────────────────────────────
-- .wm-client-foot: class · layout glyph + label on the left, the property
-- glyphs on the right. manga: paper under a 2px ink rule, tracked caps;
-- nahui: surface-0 under a 1px border-subtle rule, 11px line pictograms.

local function prop_widget(e, color)
  if e.glyph then
    return wibox.widget{ markup = span(color, e.glyph), font = palette.fonts.mono_sm,
      widget = wibox.widget.textbox }
  end
  return wibox.widget{ lineicon.new(e.icon, color), valign = "center", widget = wibox.container.place }
end

local function foot(c, drag, shown)
  local role = palette.role
  local manga = palette.skin == "manga"
  local font = manga and palette.fonts.mono_xs or palette.fonts.shell_xs
  local text = wibox.widget{ font = font, widget = wibox.widget.textbox }
  local label = wibox.widget{ font = font, widget = wibox.widget.textbox }
  -- the layout glyph slot: manga's text glyph, nahui the switcher's pictogram
  local glyph = manga and wibox.widget{ font = font, widget = wibox.widget.textbox }
    or ui.pictogram(palette.px(11), 2)
  local props = wibox.widget{ spacing = palette.dpx(5), layout = wibox.layout.fixed.horizontal }
  -- manga: tracked caps (set_caps widens the box for the trailing spacing)
  local function set(tb, markup)
    if manga then ui.set_caps(tb, markup, 820) else tb.markup = markup end
  end
  local function caps(s) return manga and s:upper() or s end

  local last
  local function paint(is_master, layout)
    local f = c == client.focus
    local accent = ink.current().color
    local m = clientbar.foot(c, is_master, layout.name, palette.skin, shown)
    local k = clientbar.key(m, f, accent)
    if k == last then return end
    last = k
    set(text, span(f and role.fg_1 or role.fg_2, caps(m.class)) .. " " .. span(role.fg_4, "·"))
    set(label, span(role.fg_3, caps(m.layout.label)))
    if manga then
      glyph.markup = span(role.fg_3, m.layout.glyph)
    else
      glyph.color, glyph.shapes = role.fg_3, pictograms.shapes[m.layout.name] or {}
      glyph:emit_signal("widget::redraw_needed")
    end
    props:reset()
    for _, e in ipairs(m.props) do
      local col = e.ink == "accent" and accent or e.ink == "agent" and role.agent or role.fg_3
      props:add(prop_widget(e, col))
    end
  end

  local bar = awful.titlebar(c, { position = "bottom", size = manga and palette.px(20) or palette.px(18),
    bg_focus = manga and palette.paper or role.surface_0, bg_normal = manga and palette.paper or role.surface_0 })
  TB.drawables[c].bottom = bar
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
  local slot = wibox.container.margin(holder)
  bar:setup{ slot, layout = wibox.layout.flex.horizontal }
  return paint, slot, holder
end

-- ── zen strip ───────────────────────────────────────────────────────────────
-- .wm-zen-strip: the title centred in 9px chrome type on the titlebar
-- colours, so focus still reads; no dot, controls, key or glyphs. manga
-- keeps its uppercase (untracked, as its top bar: tracking ellipsizes early).
local function zen_strip(c, drag)
  local role = palette.role
  local manga = palette.skin == "manga"
  -- 9px: nahui's shell_2xs; manga's mono has no 9px step, so 0.9 of its 10px
  local title = title_box(manga and density.scale_font(palette.fonts.mono_xs, 0.9) or palette.fonts.shell_2xs)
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

-- repaint every foot on s: the master and layout are per screen, so they are
-- looked up once per pass, not per client
local function refresh(s)
  local master = master_of(s)
  local layout = awful.layout.get(s)
  for c, fn in pairs(arranged) do
    if c.valid and c.screen == s then fn(c == master, layout) end
  end
end

-- what the foot draws that no arrange pass announces (focus moves, flags)
local FOOT_SIGNALS = { "focus", "unfocus", "property::class", "property::sticky", "property::ontop",
  "property::maximized", "property::fullscreen", "property::marked", "property::vimado_frozen",
  "property::vimado_scratch", "property::vimado_agent" }

function TB.setup()
  local shown = clientbar.shown(config.titlebar.props)
  local top_for = palette.skin == "nahui" and nahui_top or manga_top
  client.connect_signal("request::titlebars", function(c)
    TB.drawables[c] = {}
    local drag = drag_buttons(c)
    local top_widget, paint_top, size = top_for(c, drag)
    paint_top()
    for _, sig in ipairs{ "focus", "unfocus", "property::name" } do c:connect_signal(sig, paint_top) end

    local paint_foot, foot_slot, foot_widget = foot(c, drag, shown)
    arranged[c] = paint_foot
    local function one()
      if c.valid then paint_foot(master_of(c.screen) == c, awful.layout.get(c.screen)) end
    end
    for _, sig in ipairs(FOOT_SIGNALS) do c:connect_signal(sig, one) end
    -- the top bar's controls and the foot's master glyph follow the line's ink
    local function on_ink() paint_top(); one() end
    ink.subscribe(on_ink)
    c:connect_signal(compat.signal("unmanage"), function() ink.unsubscribe(on_ink); arranged[c] = nil; zen_swap[c] = nil end)

    local role = palette.role
    local top = awful.titlebar(c, { size = size, bg_focus = role.titlebar_bg_focus, bg_normal = role.titlebar_bg,
      fg_focus = role.titlebar_fg_focus, fg_normal = role.titlebar_fg })
    TB.drawables[c].top = top
    local top_slot = wibox.container.margin(top_widget)
    top:setup{ top_slot, layout = wibox.layout.flex.horizontal }

    -- zen: the strip takes the side's slot; the other bar is sized 0
    local strip, paint_strip = zen_strip(c, drag)
    for _, sig in ipairs{ "focus", "unfocus", "property::name" } do c:connect_signal(sig, paint_strip) end
    zen_swap[c] = function(on, side)
      if on then paint_strip() end
      top_slot.widget = (on and side == "top") and strip or top_widget
      foot_slot.widget = (on and side == "bottom") and strip or foot_widget
    end
    refresh(c.screen)
  end)

  -- master and layout change with arrange (swap, close, layout switch, float)
  awful.screen.connect_for_each_screen(function(s)
    s:connect_signal("arrange", function() refresh(s) end)
  end)
end

-- show c's zen strip on `side` ("top" | "bottom"), or its skin's bars again
function TB.zen(c, on, side)
  local swap = zen_swap[c]
  if swap then swap(on, side) end
end

return TB
