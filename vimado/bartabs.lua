-- vimado/bartabs.lua — bar tabs (#701, ADR 0030, design BarTabs): the bar's
-- tasklist as window tabs, both skins. Each tab is one vimado/draw canvas (#697:
-- glyph, props, title, mark bubble, a chip's × painted, not a widget tree);
-- the focus tab adds the – □ × controls, three small canvases (4.3 gives a
-- widget enter / leave but no motion, so each control hovers on its own).
-- Runtime; the plan, the parts and the hit test are vimado/bartab.lua.
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")
local config = require("vimado.config")
local glyphs = require("vimado.glyphs")
local ink = require("vimado.ink")
local draw = require("vimado.draw")
local hold = require("vimado.hold")
local compat = require("vimado.compat")
local lineicon = require("vimado.lineicon")
local clientprops = require("vimado.clientprops")
local mastermod = require("vimado.master")
local bartab = require("vimado.bartab")
local inset = require("vimado.inset")
local insetmat = require("vimado.insetmat")
local termname = require("vimado.termname")
local minimap = require("vimado.minimap")

local B = {}

-- a glyph-only chip's label (#768): the minimap's (minimap.labels, then what
-- runs in a terminal, then the class initial), rules guarded at the gutter's sites
local label_rules
local function cell_label(c, n)
  if not label_rules then
    label_rules = {}
    for i, r in ipairs(config.minimap.labels or {}) do
      label_rules[i] = type(r) == "function"
        and require("vimado.guard").wrap(r, ("minimap.labels[%d]"):format(i), { title = "vimado · gutter" }) or r
    end
  end
  return minimap.label(label_rules, c.class, c.name, { client = c }) or (n and n.label) or minimap.initial(c.class)
end

local function esc(s) return gears.string.xml_escape(s or "") end
local function span(col, s) return "<span foreground='" .. col .. "'>" .. s .. "</span>" end
local function nahui() return palette.skin == "nahui" end
local function cmd() return require("vimado.modes.cmd") end
local function actions(c) if c and c.valid then require("vimado.clientmenu").open(c) end end

-- the divider after each tab: manga 1px dashed ink_3, nahui 1px border_subtle
function B.divider()
  return nahui() and palette.role.border_subtle or require("vimado.ui").dash(palette.ink_3, true)
end

-- a chip's × shows on hover; at touch / tv densities (no hover) always
local function close_always() return config.density == "touch" or config.density == "tv" end

-- the text colour: the focus look is the focused client's own tab; an other
-- screen's focus tab (its last-focused client) wears chip colours (ADR 0030)
local function colours(c, focus_look)
  local role = palette.role
  if focus_look then return role.task_fg_focus end
  if c.minimized then return role.task_fg_minimized end
  return nahui() and role.fg_3 or role.task_fg_normal
end

-- the focus mark: manga a 2px underline, nahui a 2px top bracket
local function focus_mark(cr, w, h)
  local rule = palette.dpx(2)
  cr:set_source(gears.color(ink.current().color))
  cr:rectangle(0, nahui() and 0 or h - rule, w, rule)
  cr:fill()
end

-- one control: a hit_min-wide canvas, the glyph (manga) or pictogram (nahui),
-- hover as the old `ctls` cell (#517). Runs vimado/modes/cmd.lua's action.
-- The tab's focus mark, inset tone and, after the last one, divider run on over
-- them; a hovered control covers the tone, never the mark
local function control(e, client_of, last)
  local role = palette.role
  local width = math.max(palette.px(22), palette.metrics.hit_min)
  local glyph = draw.label{ font = palette.fonts.mono, markup = true }
  local hot = false
  local w = draw.canvas{ name = "vimado.bartab.ctl",
    size = function(_, h) return width, (h ~= math.huge and h) or palette.metrics.wibar_height end,
    paint = function(_, cr, cw, ch, ctx)
      local fg, fill
      if nahui() then
        fg, fill = hot and role.fg_1 or role.fg_2, hot and role.surface_3 or nil
      elseif e.danger then
        fg, fill = hot and role.bg or role.ctl_close_fg, hot and ink.current().color or nil
      else
        fg, fill = hot and role.fg_1 or role.task_fg_focus, hot and role.bg or nil
      end
      -- the focus tab's ground under them, so the controls read as its own
      cr:set_source(gears.color(fill or role.task_bg_focus))
      cr:rectangle(0, 0, cw, ch)
      cr:fill()
      local tone, c = inset.chip_tone(palette.skin), client_of()
      local toned = c and c.valid and insetmat.is(c)
      if toned and tone.band then
        local band = palette.dpx(tone.band)
        insetmat.paint(cr, tone, 0, ch - band, cw, band, false)
      elseif toned and not hot then
        insetmat.paint(cr, tone, 0, 0, cw, ch, false)
        local pw, ph = glyph:width(ctx, e.glyph) + palette.dpx(6), math.floor(ch * 0.6)
        cr:set_source(gears.color(role.task_bg_focus))
        cr:rectangle((cw - pw) / 2, math.floor((ch - ph) / 2), pw, ph)
        cr:fill()
      end
      focus_mark(cr, cw, ch)
      if last then
        local div = B.divider()
        cr:set_source(type(div) == "string" and gears.color(div) or div)
        cr:rectangle(cw - palette.dpx(1), 0, palette.dpx(1), ch)
        cr:fill()
      end
      if nahui() then
        local size = palette.px(14)
        cr:save()
        cr:translate(math.floor((cw - size) / 2), math.floor((ch - size) / 2))
        cr:scale(size / 24, size / 24)
        cr:set_source(gears.color(fg))
        lineicon.paint(cr, e.icon)
        cr:restore()
      else
        glyph:draw(cr, ctx, span(fg, e.glyph), 0, 0, cw, ch)
      end
    end }
  w:connect_signal("mouse::enter", function() hot = true; w:redraw() end)
  w:connect_signal("mouse::leave", function() hot = false; w:redraw() end)
  local function run()
    local c = client_of()
    if c and c.valid then cmd()[e.id](c) end
  end
  w:buttons(gears.table.join(hold.button(run, function() actions(client_of()) end),
    awful.button({}, 3, function() actions(client_of()) end)))
  rawset(w, "vimado_ctl", e.id)
  function w.cool() if hot then hot = false; w:redraw() end end
  return w
end

-- the tab template's create_callback: the body canvas and the controls
local function make_tab(self, c, s)
  local role = palette.role
  local title_l = draw.label{ font = nahui() and palette.fonts.shell or palette.fonts.mono_sm,
    align = "left", markup = true }
  local wide_l = draw.label{ font = nahui() and palette.fonts.shell or palette.fonts.mono_sm,
    align = "center", markup = true }
  local text_l = draw.label{ font = palette.fonts.mono_sm, markup = true }
  local cell_l = draw.label{ font = palette.fonts.mono_xs, markup = true }
  local mark_l = draw.label{ font = palette.fonts.mark, markup = true }
  -- nahui's chips pad 6px, not 8, while the gutter shows (BarSpace 4A, #769)
  local function chip_pad() return (nahui() and s.vimado_gutter_shown) and palette.pad(6) or palette.pad(8) end
  local pad, gap = chip_pad(), palette.dpx(6)
  -- one line each, centred: a narrow chip's label must ellipsize, not wrap
  local beautiful = require("beautiful")
  local title_h = beautiful.get_font_height(nahui() and palette.fonts.shell or palette.fonts.mono_sm)
  local text_h = beautiful.get_font_height(palette.fonts.mono_sm)
  local cell_h = beautiful.get_font_height(palette.fonts.mono_xs)
  local cpad, cgap = palette.px(3), palette.px(2)
  local function line(label, lh, cr, ctx, markup, x, w, h)
    label:draw(cr, ctx, markup, x, math.floor((h - lh) / 2), w, lh)
  end
  local glyph_w, prop_w, close_w = palette.px(10), palette.px(11), palette.px(14)
  local hover = false
  local st = {} -- what the last render settled: wide, look, label, props, mark
  local o = {}  -- the canvas spec; o.span is the planned width (somewm)

  -- parts' widths for bartab.body / natural; ctx: a draw context ({ dpi }).
  -- placed: a chip's × takes room only while it shows (its natural width
  -- keeps the room, so a hover never cuts a title that fit)
  local function sizes(ctx, placed)
    local nprops = #st.props
    local mark_w = 0
    if st.mark ~= "" then
      mark_w = math.max(palette.px(14), mark_l:width(ctx, st.mark) + palette.px(6))
    end
    local title = st.wide and 0 or title_l:width(ctx, esc(st.text))
    local gw = nahui() and glyph_w
      or math.max(glyph_w, text_l:width(ctx, esc(st.glyph or glyphs.app(c.class))))
    return { pad = pad, gap = gap, glyph = gw,
      props = nprops > 0 and (nprops * prop_w + (nprops - 1) * palette.dpx(3)) or 0,
      mark = mark_w, title = title,
      close = (st.wide or (placed and not (hover or close_always()))) and 0 or close_w }
  end

  -- a glyph-only chip's parts (#768): glyph, minimap label, mark; their
  -- widths and the chip's (pads, gaps, the 1px divider), at least 40px
  local function compact(ctx)
    local s_ = sizes(ctx)
    local lw = cell_l:width(ctx, esc(st.cell or ""))
    local inner = s_.glyph + cgap + lw + (s_.mark > 0 and cgap + s_.mark or 0)
    return { glyph = s_.glyph, label = lw, mark = s_.mark, inner = inner,
      width = math.max(palette.px(40), 2 * cpad + inner + palette.dpx(1)) }
  end

  -- the focus tab's "app · title" (its look: an other screen's dim bar)
  local function wide_markup(fg, look)
    local app = nahui() and st.label.app or st.label.app:upper()
    local title = st.label.title or ""
    local markup = "<span font_weight='500'>" .. span(fg, esc(app)) .. "</span>"
    if title ~= "" then
      local sep = nahui() and role.fg_4 or role.task_fg_minimized
      local name = (nahui() and look) and role.fg_3 or fg
      markup = markup .. span(sep, "  \u{00B7}  ") .. span(name, esc(title))
    end
    return markup
  end

  local function paint(_, cr, w, h, ctx)
    local accent = ink.current().color
    local look = st.look
    local joined = st.ctls -- the controls carry the tab on to its divider
    if look then
      cr:set_source(gears.color(role.task_bg_focus))
      cr:rectangle(0, 0, w, h)
      cr:fill()
    end
    local r = bartab.body(w, sizes(ctx, true))
    local fg = colours(c, look)
    if st.compact and c.urgent then fg = role.client_border_urgent end
    -- an inset (#712): manga's tone behind the chip, the label on a plate of
    -- its ground; nahui's hatched underline
    if insetmat.is(c) then
      local t = inset.chip_tone(palette.skin)
      if t.band then
        local band = palette.dpx(t.band)
        insetmat.paint(cr, t, 0, h - band, w - (joined and 0 or palette.dpx(1)), band, false)
      elseif st.compact then
        insetmat.paint(cr, t, 0, 0, w - (joined and 0 or palette.dpx(1)), h, false)
      else
        insetmat.paint(cr, t, 0, 0, w - (joined and 0 or palette.dpx(1)), h, false)
        local ph = math.floor(h * 0.6)
        local py = math.floor((h - ph) / 2)
        local function plate(x, pw) cr:rectangle(x - gap / 2, py, pw + gap, ph) end
        cr:set_source(gears.color(look and role.task_bg_focus or role.wibar_bg))
        plate(r.glyph.x, r.glyph.w)
        if r.props then plate(r.props.x, r.props.w) end
        if r.title.w > 0 then
          local tw = st.wide and math.min(r.title.w, wide_l:width(ctx, wide_markup(fg, look))) or r.title.w
          plate(st.wide and r.title.x + (r.title.w - tw) / 2 or r.title.x, tw)
        end
        if r.mark then plate(r.mark.x, r.mark.w) end
        if r.close then plate(r.close.x, r.close.w) end
        cr:fill()
      end
    end
    if look then focus_mark(cr, w, h) end -- over the tone, as on the controls
    if not joined then
      local div = B.divider()
      cr:set_source(type(div) == "string" and gears.color(div) or div)
      cr:rectangle(w - palette.dpx(1), 0, palette.dpx(1), h)
      cr:fill()
    end
    if st.compact then
      -- glyph-only (#768): glyph, minimap label, mark, centred; name in the tooltip
      local k = compact(ctx)
      local x = math.floor((w - palette.dpx(1) - k.inner) / 2)
      if nahui() then
        local d = palette.px(5)
        cr:set_source(gears.color(fg))
        cr:arc(x + k.glyph / 2, h / 2, d / 2, 0, 2 * math.pi)
        cr:fill()
      else
        line(text_l, text_h, cr, ctx, span(fg, esc(st.glyph or glyphs.app(c.class))), x, k.glyph, h)
      end
      x = x + k.glyph + cgap
      line(cell_l, cell_h, cr, ctx, "<span font_weight='500'>" .. span(fg, esc(st.cell or "")) .. "</span>",
        x, k.label, h)
      x = x + k.label + cgap
      if k.mark > 0 then
        local mh = palette.px(14)
        local my = math.floor((h - mh) / 2)
        cr:set_source(gears.color(role.task_mark))
        cr:rectangle(x, my, k.mark, mh)
        cr:fill()
        mark_l:draw(cr, ctx, "<span font_weight='700'>" .. span(role.task_mark_fg, esc(st.mark)) .. "</span>",
          x, my, k.mark, mh)
      end
      return
    end
    -- glyph: manga the app glyph, nahui the 5px focus dot
    if nahui() then
      local d = palette.px(5)
      cr:set_source(gears.color(look and accent or role.fg_4))
      cr:arc(r.glyph.x + r.glyph.w / 2, h / 2, d / 2, 0, 2 * math.pi)
      cr:fill()
    else
      line(text_l, text_h, cr, ctx, span(look and accent or fg, esc(st.glyph or glyphs.app(c.class))), r.glyph.x, r.glyph.w, h)
    end
    if r.props then
      local x = r.props.x
      for _, e in ipairs(st.props) do
        local col = e.id == "master" and accent or (nahui() and role.fg_3 or role.task_fg_minimized)
        if e.glyph then
          line(text_l, text_h, cr, ctx, span(col, e.glyph), x, prop_w, h)
        else
          cr:save()
          cr:translate(x, math.floor((h - prop_w) / 2))
          cr:scale(prop_w / 24, prop_w / 24)
          cr:set_source(gears.color(col))
          lineicon.paint(cr, e.icon)
          cr:restore()
        end
        x = x + prop_w + palette.dpx(3)
      end
    end
    if r.title.w > 0 then
      local label = st.wide and wide_l or title_l
      local markup
      if st.wide then
        markup = wide_markup(fg, look)
      else
        markup = span(fg, esc(st.text))
        if c.minimized then markup = "<i>" .. markup .. "</i>" end
      end
      line(label, title_h, cr, ctx, markup, r.title.x, r.title.w, h)
    end
    if r.mark then
      local mh = palette.px(14)
      local my = math.floor((h - mh) / 2)
      -- the mark badge (#705): bold task-mark-fg on solid task-mark, as the gutter's
      cr:set_source(gears.color(role.task_mark))
      cr:rectangle(r.mark.x, my, r.mark.w, mh)
      cr:fill()
      mark_l:draw(cr, ctx, "<span font_weight='700'>" .. span(role.task_mark_fg, esc(st.mark)) .. "</span>",
        r.mark.x, my, r.mark.w, mh)
    end
    if r.close then
      line(text_l, text_h, cr, ctx, span(nahui() and role.fg_3 or role.ctl_close_fg, "\u{00D7}"), r.close.x, r.close.w, h)
    end
  end

  o.name = "vimado.bartab"
  o.screen = s
  o.paint = paint
  o.size = function(width, height)
    local h = (height ~= math.huge and height) or palette.metrics.wibar_height
    -- somewm rasters the canvas as it is made, before the first render
    if st.text == nil then return 0, h end
    -- the focus tab fills what it is given; on somewm, before the first plan
    -- gave it a span, the plan's floor
    if st.wide then return (width ~= math.huge and width) or palette.px(180), h end
    return math.min(width, self.vimado_natural({ dpi = s.dpi })), h
  end
  local body = draw.canvas(o)

  local ctls = wibox.layout.fixed.horizontal()
  local cools = {}
  for i, e in ipairs(bartab.CONTROLS) do
    local w = control(e, function() return c end, i == #bartab.CONTROLS)
    cools[#cools + 1] = w.cool
    ctls:add(w)
  end
  ctls.visible = false
  self:set_second(body)
  self:set_third(ctls)

  -- the plan's measure: a chip's natural width (capped at task_max), the
  -- focus tab's controls (its width beside the body)
  function self.vimado_natural(ctx)
    return math.min(palette.metrics.task_max, bartab.natural(sizes(ctx)))
  end
  -- what this tab takes in full (bartab.hint's want): a chip its natural
  -- width, the focus tab its whole title and controls
  function self.vimado_want(ctx)
    if not st.wide then return self.vimado_natural(ctx) end
    local o2 = sizes(ctx)
    o2.title = wide_l:width(ctx, wide_markup(role.fg_1, false))
    return bartab.natural(o2) + self.vimado_ctls_w()
  end
  -- the plan's glyph-only width (bartab.plan's glyph, #768)
  function self.vimado_glyph_w(ctx) return compact(ctx).width end
  -- the plan's pick: glyph-only or not; the name moves to a tooltip
  local tip
  function self.vimado_compact(on)
    on = on and not st.wide or false
    if st.compact == on then return end
    st.compact = on
    if on and not tip then
      tip = awful.tooltip{ timer_function = function() return esc(st.text or "") end, delay_show = 0.4 }
    end
    if tip then
      if on then tip:add_to_object(body) else tip:remove_from_object(body) end
    end
    body:redraw()
  end
  function self.vimado_ctls_w()
    if not ctls.visible then return 0 end
    return #bartab.CONTROLS * math.max(palette.px(22), palette.metrics.hit_min)
  end
  -- somewm: Clay offers a surface no width; the plan gives it one
  function self.vimado_span(width)
    local w = math.max(1, width - self.vimado_ctls_w())
    if o.span == w then return end
    o.span = w
    body:relayout()
  end

  body:connect_signal("mouse::enter", function() hover = true; if not st.wide then body:redraw() end end)
  body:connect_signal("mouse::leave", function() hover = false; if not st.wide then body:redraw() end end)
  body:connect_signal("button::press", function(_, x, _, button)
    if button == 2 then actions(c); return end
    if button ~= 1 then return end
    local r = bartab.body(o.span or rawget(body, "vimado_w") or 0, sizes({ dpi = s.dpi }, true))
    if not st.compact and bartab.hit(r, x) == "close" then
      require("vimado.freezer").close(c)
      return
    end
    local function click()
      if not c.valid or bartab.click(st.look) == "none" then return end
      c:emit_signal("request::activate", "tasklist", { raise = true })
    end
    if hold.on() then hold.press(click, function() actions(c) end) else click() end
  end)
  -- 4.3: the width the row placed the body at, for the hit test (somewm: o.span)
  if not compat.somewm then
    local drawf = body.draw
    body.draw = function(wdg, ctx, cr, w, h)
      rawset(wdg, "vimado_w", w)
      return drawf(wdg, ctx, cr, w, h)
    end
  end

  local drawn
  self.vimado_client = c
  self.render = function()
    if not c.valid then return end
    local focus = client.focus
    local wide = self.vimado_wide or false
    local look = wide and focus == c
    local n = termname.client(c, config) -- a terminal's program (#710)
    local label = bartab.label(c, wide, config.tasklist.max_chars, n)
    local glyph = termname.glyph(c.class, n)
    local text = wide and bartab.text(label) or label.title
    local plist = clientprops.list(clientprops.state(c, mastermod.pick(awful.client.tiled(c.screen)) == c), palette.skin)
    -- a chip shows only the floating glyph (design BarTabs), and the sticky one
    -- while layers pin (design Layers, #733)
    if not wide then plist = bartab.chip_props(plist, config.layers ~= false) end
    local ids = {}
    for i, e in ipairs(plist) do ids[i] = e.id end
    local ctl_on = #bartab.controls(c, focus, s) > 0 and wide
    local cell = cell_label(c, n)
    local gut = s.vimado_gutter_shown and true or false
    local key = table.concat({ tostring(wide), tostring(look), tostring(c.minimized), ink.current().color,
      text, glyph, c.vimado_mark or "", table.concat(ids, ","), tostring(ctl_on), cell, tostring(c.urgent), tostring(gut) }, "\0")
    if key == drawn then return end
    local resized = not drawn or st.text ~= text or st.glyph ~= glyph or st.mark ~= (c.vimado_mark or "")
      or st.cell ~= cell or st.gut ~= gut
      or #st.props ~= #plist or st.wide ~= wide or ctls.visible ~= ctl_on
    drawn = key
    st.wide, st.look, st.label, st.text, st.props, st.mark = wide, look, label, text, plist, c.vimado_mark or ""
    st.glyph, st.cell, st.gut, st.ctls = glyph, cell, gut, ctl_on
    pad = chip_pad()
    if wide then st.compact = false end
    -- other tasks show the window title: vimado_widget_tree withholds it without the MCP private tier
    rawset(body, "vimado_text", text)
    rawset(body, "vimado_private", true)
    if ctls.visible ~= ctl_on then
      -- hidden under the pointer (a click closed or minimized it): no mouse::leave
      if not ctl_on then for _, f in ipairs(cools) do f() end end
      ctls.visible = ctl_on
    end
    self.vimado_focused = c == focus
    if resized then body:relayout() end
    body:redraw()
  end
  self.render()
end

-- nahui's hint gives way to the tabs (#707): its level from what they want,
-- on the room the two share (`width`: the tabs' own, the hint's beside it).
-- -> the tabs' width once the hint has its new level
local function give_way(s, ws, ctx, width)
  local hint = s.vimado_hint
  if not hint then return width end
  local want = 0
  for _, w in ipairs(ws) do want = want + w.vimado_want(ctx) end
  local room = width + hint.levels[hint.level]
  local level = bartab.hint(hint.levels, room, want)
  hint.set(level)
  return room - hint.levels[level]
end

-- the 4.3 row: chips at their natural widths, the focus tab the rest
-- (bartab.plan), `+n` after them. `more` is not a child (awful resets the
-- children on every update), only placed after them.
local function tab_layout(more, s)
  local min = palette.px(56)
  return draw.row{ layout = function(self, ctx, width, height)
    local base = wibox.widget.base
    local ws = self._private.widgets
    local nat, gly, wide = {}, {}, nil
    for i, w in ipairs(ws) do
      -- fit_widget records the dependency: a tab's relayout (it became the
      -- focus tab) then clears this row's layout cache too
      base.fit_widget(self, ctx, w, width, height)
      nat[i] = w.vimado_natural(ctx)
      gly[i] = w.vimado_glyph_w(ctx)
      if w.vimado_wide then wide = i end
    end
    give_way(s, ws, ctx, width)
    local wide_min = palette.px(180) + (wide and ws[wide].vimado_ctls_w() or 0)
    local p = bartab.plan(nat, width, min, more.measure(ctx, #ws, height), wide, wide_min, gly)
    for i, w in ipairs(ws) do w.vimado_compact(p.glyph[i]) end
    local res, x = {}, 0
    for _, i in ipairs(p.order) do
      res[#res + 1] = base.place_widget_at(ws[i], x, 0, p.widths[i], height)
      x = x + p.widths[i]
    end
    local folded = {}
    for _, i in ipairs(p.folded) do folded[#folded + 1] = ws[i].vimado_client end
    more.folded = folded
    if p.hidden > 0 then
      more.show(p.hidden, p.cursor)
      res[#res + 1] = base.place_widget_at(more, x, 0, math.min(more.measure(ctx, #ws, height), width - x), height)
    end
    return res
  end }
end

-- the focus tab of the list's widgets: flags each, re-renders a change
local function mark_wide(s, ws)
  local list = {}
  for i, w in ipairs(ws) do list[i] = w.vimado_client end
  local wide = bartab.wide(list, client.focus, awful.client.focus.history.list)
  for i, w in ipairs(ws) do
    local on = i == wide
    if w.vimado_wide ~= on then
      w.vimado_wide = on
      if w.render then w.render() end
    elseif w.render then
      w.render()
    end
  end
  return wide
end

-- somewm (#414): the plan on the tasklist's solved box, as wibar's
-- somewm_plan: each shown tab's canvas gets its planned span, the folded ones
-- leave the row, `more` after them
local function somewm_plan(s, more)
  local min = palette.px(56)
  local row, tasks, width = nil, {}, nil
  local function apply()
    if not row then return end
    local wide = mark_wide(s, tasks)
    local kids = tasks
    if width then
      local ctx, h = { screen = s, dpi = s.dpi }, palette.metrics.wibar_height
      local nat, gly = {}, {}
      for i, w in ipairs(tasks) do nat[i], gly[i] = w.vimado_natural(ctx), w.vimado_glyph_w(ctx) end
      -- Clay holds a span as a minimum: plan on the room the hint leaves next
      local room = give_way(s, tasks, ctx, width)
      local wide_min = palette.px(180) + (wide and tasks[wide].vimado_ctls_w() or 0)
      local p = bartab.plan(nat, room, min, more.measure(ctx, #tasks, h), wide, wide_min, gly)
      for i, w in ipairs(tasks) do w.vimado_compact(p.glyph[i]) end
      kids = {}
      for _, i in ipairs(p.order) do
        tasks[i].vimado_span(p.widths[i])
        kids[#kids + 1] = tasks[i]
      end
      local folded = {}
      for _, i in ipairs(p.folded) do folded[#folded + 1] = tasks[i].vimado_client end
      more.folded = folded
      if p.hidden > 0 then
        more.show(p.hidden, p.cursor)
        kids[#kids + 1] = more
      end
    end
    local old = row.children
    local same = #kids == #old
    for i = 1, #kids do same = same and kids[i] == old[i] end
    if not same then row.children = kids end
  end
  -- a planned span is a minimum width to Clay: the focus tab's would hold
  -- the bar at the old screen's width. A new geometry drops every span to
  -- its natural width, so the next solve measures the new room.
  local function shrink()
    width = nil
    local ctx = { screen = s, dpi = s.dpi }
    for _, w in ipairs(tasks) do w.vimado_span(w.vimado_natural(ctx) + w.vimado_ctls_w()) end
  end
  s:connect_signal("property::geometry", shrink)
  return {
    set = function(w, list) row, tasks = w, list; apply() end,
    solved = function(box)
      width = box and box.width or width
      apply()
    end,
    undo = function() s:disconnect_signal("property::geometry", shrink) end,
  }
end

-- build(s, undo, o) -> the tab row, an awful.widget.tasklist (s.mytasklist).
-- o: { more = the `+n` task, keep = wibar's keep_children }
function B.build(s, undo, o)
  local more = o.more
  local plan = compat.somewm and somewm_plan(s, more)
  local set = plan and plan.set or function(w, list)
    mark_wide(s, list)
    local old = w.children
    local same = #list == #old
    for i = 1, #list do same = same and list[i] == old[i] end
    if not same then w.children = list end
  end
  local tl = awful.widget.tasklist{
    screen = s,
    filter = awful.widget.tasklist.filter.currenttags,
    layout = compat.somewm and wibox.layout.fixed.horizontal() or tab_layout(more, s),
    update_function = o.keep(set),
    widget_template = {
      layout = wibox.layout.align.horizontal,
      create_callback = function(self, c) make_tab(self, c, s) end,
      update_callback = function(self) self.render() end,
    },
  }
  -- what a tab draws that awful's tasklist doesn't watch: the letter marks
  -- (#164), the class, the property glyphs
  local function refresh() tl._do_tasklist_update() end
  local watched = { "property::vimado_mark", "property::class", "property::fullscreen", "property::marked",
    "property::vimado_frozen", "property::vimado_scratch", "property::vimado_agent", "property::vimado_docked",
    "property::floating", "property::maximized", "property::sticky", "property::ontop" }
  for _, name in ipairs(watched) do client.connect_signal(name, refresh) end
  local master
  local function on_arrange()
    local m = mastermod.pick(awful.client.tiled(s))
    if m ~= master then master = m; refresh() end
  end
  s:connect_signal("arrange", on_arrange)
  ink.subscribe(refresh)
  local function on_gutter(gs) if gs == s then refresh() end end
  awesome.connect_signal("vimado::gutter_shown", on_gutter)
  undo[#undo + 1] = function()
    awesome.disconnect_signal("vimado::gutter_shown", on_gutter)
    for _, name in ipairs(watched) do client.disconnect_signal(name, refresh) end
    s:disconnect_signal("arrange", on_arrange)
    ink.unsubscribe(refresh)
  end
  if plan then undo[#undo + 1] = plan.undo end
  tl.vimado_plan = plan
  tl.vimado_tabs = true
  return tl
end

return B
