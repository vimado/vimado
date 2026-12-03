-- vimado/titlebars.lua — titlebars per skin; nahui's are further down. ASCII
-- manga titlebars (colors_and_type.css
-- .mt-window .window-title / .window-foot, styles.css .master-tag): ink bar,
-- app glyph in the live ink, tracked-caps app name, the window title as a dim
-- path, – □ × controls, an "M" badge on the tiled master; and a paper foot
-- with "● master · <layout>" and the path.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local ink = require("vimado.ink")
local menus = require("vimado.menus")
local layouts = require("vimado.layouts")
local ui = require("vimado.ui")
local skin = require("vimado.skin")
local markbubble = require("vimado.markbubble")

local TB = {}

-- client -> fn(is_master, layout): repaints its badge and foot
local arranged = setmetatable({}, { __mode = "k" })
-- client -> { top, bottom } wibox.drawables, for vimado_widget_tree: asking
-- awful.titlebar again would re-apply the size
TB.drawables = setmetatable({}, { __mode = "k" })

local function span(color, text)
  return "<span foreground='" .. color .. "'>" .. ui.esc(text) .. "</span>"
end

-- glyph per launcher app (mockup LAUNCHER_APPS), ◐ for anything else
local function glyph_for(c)
  local class = (c.class or ""):lower()
  for _, a in ipairs(menus.apps(config)) do
    if a.name == class then return a.glyph end
  end
  return "◐"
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

-- the master of a tiled layout gets the badge; floating clients never do
local function refresh(s)
  local master = awful.client.getmaster(s)
  local layout = awful.layout.get(s)
  for c, fn in pairs(arranged) do
    if c.valid and c.screen == s then fn(c == master and not c.floating, layout) end
  end
end

-- .window-foot: 2px ink rule over paper, ink_3 tracked caps
local function foot(c, drag)
  local state = wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
  -- fills the middle slot (no place: that would shrink it to the
  -- spacing-short fit width); the bar is one line tall, so it can't wrap
  local path = wibox.widget{ font = palette.fonts.mono_xs, ellipsize = "start", wrap = "char",
    align = "right", widget = wibox.widget.textbox }
  -- a window title: vimado_widget_tree withholds it without the MCP private tier
  rawset(path, "vimado_private", true)
  local role, label = "stack", ""
  local function paint()
    ui.set_caps(state, span(ink.current().color, "●") .. " "
      .. span(palette.ink_3, (role .. " · " .. label):upper()), 820)
  end
  local function set_path()
    path.markup = "<span letter_spacing='820'>" .. span(palette.ink_3, (c.name or ""):upper()) .. "</span>"
  end
  set_path()
  c:connect_signal("property::name", set_path)
  local bar = awful.titlebar(c, { position = "bottom", size = palette.px(20),
    bg_focus = palette.paper, bg_normal = palette.paper })
  TB.drawables[c].bottom = bar
  bar:setup{
    {
      {
        state,
        { path, left = palette.dpx(16), widget = wibox.container.margin },
        nil,
        layout = wibox.layout.align.horizontal,
      },
      left = palette.dpx(12), right = palette.dpx(12), top = palette.dpx(3), bottom = palette.dpx(3), widget = wibox.container.margin,
    },
    top = palette.dpx(2), color = palette.ink, buttons = drag, widget = wibox.container.margin,
  }
  return function(master, layout)
    role = c.floating and "float" or (master and "master" or "stack")
    label = layouts.label(layout)
    paint()
  end, paint
end

-- ── nahui titlebar (components/Client, fllowm shell) ───────────────────────
-- 22px surface-0 strip over a 1px border-subtle rule: 5px focus dot, the app
-- name, its path at .7 opacity, the Mod+N tag key on the right. No buttons,
-- no master badge, no footer; borders come from theme.lua's role tokens.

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

local function nahui_setup()
  local role = palette.role
  client.connect_signal("request::titlebars", function(c)
    local drag = gears.table.join(
      awful.button({}, 1, function()
        c:emit_signal("request::activate", "titlebar", { raise = true })
        awful.mouse.client.move(c)
      end),
      awful.button({}, 3, function()
        c:emit_signal("request::activate", "titlebar", { raise = true })
        awful.mouse.client.resize(c)
      end))

    local dot_slot, dot = nahui_dot()
    local name = wibox.widget{ font = palette.fonts.shell_sm, widget = wibox.widget.textbox }
    local path = wibox.widget{ font = palette.fonts.shell_sm, ellipsize = "end", wrap = "char",
      forced_height = palette.px(14), widget = wibox.widget.textbox }
    -- a window title: vimado_widget_tree withholds it without the MCP private tier
    rawset(path, "vimado_private", true)
    local key = wibox.widget{ font = palette.fonts.shell_xs, widget = wibox.widget.textbox }

    -- focus recolours dot, name and path; the bg is the same surface either way
    local function paint()
      local f = c == client.focus
      local fg = f and role.titlebar_fg_focus or role.titlebar_fg
      local bg = f and role.titlebar_bg_focus or role.titlebar_bg
      dot.color = f and role.accent or role.fg_4
      dot:emit_signal("widget::redraw_needed")
      name.markup = medium(fg, c.class or "App")
      path.markup = medium(palette.blend(fg, bg, 0.7), c.name or "")
    end
    -- .wm-title-key: the client's tag key (Mod+N), none when it has no tag
    local function set_key()
      local t = c.first_tag
      key.visible = t ~= nil
      key.markup = t and medium(role.fg_3, "Mod+" .. t.index) or ""
    end
    -- is-frozen (#169): the word after the path, before the Mod+N key
    local frozen = wibox.widget{ font = palette.fonts.shell_xs, visible = false, widget = wibox.widget.textbox }
    local function set_frozen()
      frozen.visible = c.vimado_frozen == true
      frozen.markup = medium(role.fg_3, skin.text(palette.skin, "frozen"))
    end
    -- letter mark (#164): a bubble before the frozen word
    local mark = wibox.widget(markbubble.template())
    local function set_mark() markbubble.set(mark, c.vimado_mark) end
    paint(); set_key(); set_frozen(); set_mark()
    c:connect_signal("property::vimado_frozen", set_frozen)
    c:connect_signal("property::vimado_mark", set_mark)
    for _, sig in ipairs{ "focus", "unfocus", "property::name", "property::class" } do
      c:connect_signal(sig, paint)
    end
    c:connect_signal("tagged", set_key)
    c:connect_signal("untagged", set_key)

    awful.titlebar(c, { size = palette.px(22), bg_focus = role.titlebar_bg_focus, bg_normal = role.titlebar_bg,
      fg_focus = role.titlebar_fg_focus, fg_normal = role.titlebar_fg }):setup{
      {
        {
          { dot_slot, name, spacing = palette.dpx(10), layout = wibox.layout.fixed.horizontal },
          -- one line, ellipsized: align lays it out full height, place keeps it
          { { path, valign = "center", halign = "left", widget = wibox.container.place },
            left = palette.dpx(10), right = palette.dpx(10), widget = wibox.container.margin },
          { mark, frozen, key, spacing = palette.dpx(8), layout = wibox.layout.fixed.horizontal },
          layout = wibox.layout.align.horizontal,
        },
        left = palette.dpx(10), right = palette.dpx(6), widget = wibox.container.margin,
      },
      bottom = palette.dpx(1), color = role.border_subtle, buttons = drag,
      widget = wibox.container.margin,
    }
  end)
end

function TB.setup()
  if palette.skin == "nahui" then return nahui_setup() end
  client.connect_signal("request::titlebars", function(c)
    TB.drawables[c] = {}
    local drag = gears.table.join(
      awful.button({}, 1, function()
        c:emit_signal("request::activate", "titlebar", { raise = true })
        awful.mouse.client.move(c)
      end),
      awful.button({}, 3, function()
        c:emit_signal("request::activate", "titlebar", { raise = true })
        awful.mouse.client.resize(c)
      end))

    local icon = wibox.widget{ font = palette.fonts.mono, widget = wibox.widget.textbox }
    local name = ui.caps(span(palette.paper, (c.class or "app"):upper()), palette.fonts.mono_sm, 850)
    local path = wibox.widget{ font = palette.fonts.mono_xs, ellipsize = "end", wrap = "char",
      forced_height = palette.px(14), widget = wibox.widget.textbox }
    -- a window title: vimado_widget_tree withholds it without the MCP private tier
    rawset(path, "vimado_private", true)
    local function set_path() path.markup = span(palette.ink_4, c.name or "") end
    set_path()
    c:connect_signal("property::name", set_path)

    -- is-frozen (#169): a word, so the state never rests on the border colour
    local frozen = wibox.widget{ font = palette.fonts.mono_xs, visible = false, widget = wibox.widget.textbox }
    local function set_frozen()
      frozen.visible = c.vimado_frozen == true
      frozen.markup = "<span letter_spacing='820'>"
        .. span(palette.role.titlebar_fg_focus, skin.text(palette.skin, "frozen"):upper()) .. "</span>"
    end
    set_frozen()
    c:connect_signal("property::vimado_frozen", set_frozen)

    local badge_text = wibox.widget{ font = palette.fonts.mono_xs, widget = wibox.widget.textbox }
    local badge_bg = wibox.widget{
      { badge_text, left = palette.dpx(5), right = palette.dpx(5), widget = wibox.container.margin },
      widget = wibox.container.background,
    }
    local badge = wibox.widget{ badge_bg, valign = "center", visible = false,
      widget = wibox.container.place }
    local arrange_foot, paint_foot = foot(c, drag)
    -- arrange fires on every layout pass; what the badge and foot draw only
    -- changes with these three, so an unchanged pass repaints nothing (#254)
    local last_master, last_floating, last_label
    arranged[c] = function(master, layout)
      local label = layouts.label(layout)
      if master == last_master and c.floating == last_floating and label == last_label then return end
      last_master, last_floating, last_label = master, c.floating, label
      badge.visible = master
      arrange_foot(master, layout)
    end

    local min, rmin = ctl("–", false, function() c.minimized = true end)
    local max, rmax = ctl("□", false, function() c.maximized = not c.maximized; c:raise() end)
    local close, rclose = ctl("×", true, function() require("vimado.freezer").close(c) end)

    -- accents follow the tag's ink; drop the subscriber with the client
    -- ink.set calls every subscriber on every tag switch, changed or not
    local painted
    local function repaint(state)
      if state.color == painted then return end
      painted = state.color
      icon.markup = span(state.color, glyph_for(c))
      badge_bg.bg = state.color
      badge_text.markup = span(palette.paper, "M")
      rmin(); rmax(); rclose()
      paint_foot()
    end
    repaint(ink.current())
    local sub = ink.subscribe(repaint)
    -- the app glyph and name follow the class, which can be set after manage
    c:connect_signal("property::class", function()
      ui.set_caps(name, span(palette.paper, (c.class or "app"):upper()), 850)
      painted = nil; repaint(ink.current())
    end)
    c:connect_signal("unmanage", function() ink.unsubscribe(sub); arranged[c] = nil end)

    -- bg_focus/bg_normal: .mt-window.blur .window-title fades to ink_3
    local top = awful.titlebar(c, { size = palette.px(26), bg_focus = palette.role.titlebar_bg_focus, bg_normal = palette.role.titlebar_bg,
      fg_focus = palette.role.titlebar_fg_focus, fg_normal = palette.role.titlebar_fg })
    TB.drawables[c].top = top
    top:setup{
      {
        { icon, name, spacing = palette.dpx(10), layout = wibox.layout.fixed.horizontal },
        left = palette.dpx(12), right = palette.dpx(10), buttons = drag, widget = wibox.container.margin,
      },
      -- one line, ellipsized: align lays it out full height, place keeps it
      { { path, valign = "center", halign = "left", widget = wibox.container.place },
        buttons = drag, layout = wibox.layout.flex.horizontal },
      {
        { frozen, right = palette.dpx(8), widget = wibox.container.margin },
        { badge, right = palette.dpx(6), widget = wibox.container.margin },
        min, max, close,
        { right = palette.dpx(6), widget = wibox.container.margin },
        layout = wibox.layout.fixed.horizontal,
      },
      layout = wibox.layout.align.horizontal,
    }
    refresh(c.screen)
  end)

  -- master changes with every arrange (swap, close, layout switch, float)
  awful.screen.connect_for_each_screen(function(s)
    s:connect_signal("arrange", function() refresh(s) end)
  end)
end

return TB
