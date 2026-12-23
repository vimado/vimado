-- vimado/draw.lua — the drawing layer under vimado's self-drawn widgets (#387,
-- ADR 0023 A). On awesome 4.3 each primitive is a fit/draw widget that paints
-- as vimado's widgets always have. somewm's Clay refuses a widget that draws
-- itself, so there a primitive is an imagebox over a cairo surface vimado paints
-- (re-rastered on every change), or Clay containers. Geometry lives in the pure
-- vimado.drawgeom; hit tests stay with their callers' pure rects (vimado.minimap).
-- A new self-drawn widget is a primitive here, never its own :draw.
-- Requires stay inside the functions, as in vimado.compat.
local compat = require("vimado.compat")
local G = require("vimado.drawgeom")

local D = {}

local function color(c)
  return require("gears").color(type(c) == "function" and c() or c)
end

-- properties: setting one repaints when it changes; read back as fields.
-- false stands for unset (a nil default would leave no setter behind).
local function add_props(w, props, state)
  for k, v in pairs(props or {}) do
    state[k] = v
    rawset(w, "set_" .. k, function(self, val)
      if state[k] == val then return end
      state[k] = val
      self:redraw()
    end)
    rawset(w, "get_" .. k, function() return state[k] end)
  end
end

-- canvas{ size, paint, name, props, span, screen }: the base primitive (a
-- sized box that paints itself; the minimap's cell grid is one).
--   size(width, height) -> w, h: the box for the space offered, as :fit
--   paint(self, cr, w, h, ctx): ctx is awesome's draw context; on somewm
--     only { dpi }, `screen`'s (default the primary), for D.label
--   props: { name = default }, repainting properties (w.color = ...); false
--     for unset
--   span: somewm only, the width offered there (Clay offers no width to a
--     surface); a size that fills the width needs it
-- :redraw() after a change inside the box, :relayout() when its size changed.
function D.canvas(o)
  local wibox = require("wibox")
  local state = {}
  if not compat.somewm then
    local w = wibox.widget.base.make_widget(nil, o.name, { enable_properties = true })
    function w:fit(_, width, height) return o.size(width, height) end
    function w:draw(ctx, cr, width, height) o.paint(self, cr, width, height, ctx) end
    function w:redraw() self:emit_signal("widget::redraw_needed") end
    function w:relayout() self:emit_signal("widget::layout_changed") end
    add_props(w, o.props, state)
    return w
  end
  local cairo = require("lgi").cairo
  local w = wibox.widget.imagebox(nil, false)
  -- Clay's warnings name a widget by it
  rawset(w, "widget_name", o.name or "vimado.draw.canvas")
  local function raster(self)
    local width, height = o.size(o.span or math.huge, math.huge)
    if width == math.huge or height == math.huge then
      error((o.name or "vimado.draw canvas") .. ": fills the width; give it a span on somewm", 2)
    end
    if width <= 0 or height <= 0 then self.image = nil; return end
    local surf = cairo.ImageSurface(cairo.Format.ARGB32, math.ceil(width), math.ceil(height))
    local s = o.screen and o.screen.valid and o.screen or screen.primary
    o.paint(self, cairo.Context(surf), width, height, { dpi = s.dpi })
    self.image = surf
  end
  rawset(w, "redraw", raster)
  rawset(w, "relayout", raster)
  add_props(w, o.props, state)
  raster(w)
  return w
end

-- box(child, off, color): the hard offset shadow (CSS `box-shadow: Npx Npx 0
-- ink`), an ink block shifted by `off` under the child. The corners it leaves
-- show what's behind (pseudo-transparency without a compositor). `ink` a
-- colour or a function read at every paint (at build time on somewm).
function D.box(child, off, ink)
  local wibox = require("wibox")
  if compat.somewm then
    -- the L of ink right of and under the child, as two sized bars (Clay
    -- drops an empty box in a stack, and a margin's colour paints the
    -- corners); a bar's other side grows along the child
    local function bar(w, h)
      return wibox.widget{ wibox.widget.textbox(), forced_width = w, forced_height = h,
        bg = type(ink) == "function" and ink() or ink, widget = wibox.container.background }
    end
    return wibox.widget{
      { child, { bar(off, nil), top = off, widget = wibox.container.margin },
        layout = wibox.layout.fixed.horizontal },
      { bar(nil, off), left = off, widget = wibox.container.margin },
      layout = wibox.layout.fixed.vertical,
    }
  end
  local w = wibox.widget.base.make_widget(nil, nil, { enable_properties = true })
  function w:fit(ctx, width, height)
    local cw, ch = compat.fit(ctx, child, width - off, height - off, self)
    return cw + off, ch + off
  end
  function w:layout(_, width, height)
    return { wibox.widget.base.place_widget_at(child, 0, 0, width - off, height - off) }
  end
  function w:draw(_, cr, width, height)
    cr:set_source(color(ink))
    cr:rectangle(off, off, width - off, height - off)
    cr:fill()
  end
  return w
end

-- dot{ size, line, name }: a round dot, size x size. Properties: `color` fills
-- it, else `ring` strokes a `line`-wide ring inside it; `dim` paints the fill
-- at 45% (the bar's pulse). Nothing is drawn while both are unset.
function D.dot(o)
  return D.canvas{ name = o.name or "vimado.draw.dot",
    props = { color = o.color or false, ring = o.ring or false, dim = false },
    size = function() return o.size, o.size end,
    paint = function(self, cr, w, h)
      if self.ring then
        local cx, cy, r = G.dot(w, h, o.line)
        cr:set_source(color(self.ring))
        cr:set_line_width(o.line)
        cr:arc(cx, cy, r, 0, 2 * math.pi)
        cr:stroke()
      elseif self.color then
        local cx, cy, r = G.dot(w, h)
        cr:set_source(color(self.color))
        cr:arc(cx, cy, r, 0, 2 * math.pi)
        if self.dim then
          cr:clip()
          cr:paint_with_alpha(0.45)
        else
          cr:fill()
        end
      end
    end }
end

-- rule{ color, line, height, dash, offset, span }: a horizontal rule through
-- the middle of a `height`-tall box as wide as offered; `dash` a cairo dash
-- list started `offset` into its pattern (default 0).
function D.rule(o)
  return D.canvas{ name = o.name or "vimado.draw.rule", span = o.span,
    size = function(width) return width, o.height end,
    paint = function(_, cr, w, h)
      cr:set_source(color(o.color))
      cr:set_line_width(o.line)
      if o.dash then cr:set_dash(o.dash, o.offset or 0) end
      local y = G.rule_y(h)
      cr:move_to(0, y); cr:line_to(w, y)
      cr:stroke()
    end }
end

-- tone(cr, t, fg, bg, x, y, w, h, scale): fills the box with an inset's tone
-- (vimado/inset.lua tone(): screentone dots or 135° hairlines; pitch, radius,
-- line in 96-dpi px times `scale`) in fg over bg (nil: none) — a paint step
-- for canvases (the mat, a chip, a minimap cell), not a widget. One
-- repeating tile per look, kept: a mat repaints on every focus change.
local tiles = {}
function D.tone(cr, t, fg, bg, x, y, w, h, scale)
  if w <= 0 or h <= 0 then return end
  if bg then
    cr:set_source(color(bg))
    cr:rectangle(x, y, w, h)
    cr:fill()
  end
  local p = math.max(2, math.floor(t.pitch * scale + 0.5))
  local key = table.concat({ t.kind, p, t.radius or t.line, tostring(fg) }, "|")
  local pat = tiles[key]
  if not pat then
    local cairo = require("lgi").cairo
    local surf = cairo.ImageSurface.create(cairo.Format.ARGB32, p, p)
    local tc = cairo.Context.create(surf)
    tc:set_source(color(fg))
    if t.kind == "dots" then
      tc:arc(p / 2, p / 2, t.radius * scale, 0, 2 * math.pi)
      tc:fill()
    else -- x + y = c lines, the tile's corners too, so tiles join seamlessly
      tc:set_line_width(t.line * scale)
      for _, c in ipairs({ 0, p, 2 * p }) do
        tc:move_to(c + 1, -1)
        tc:line_to(-1, c + 1)
      end
      tc:stroke()
    end
    pat = cairo.Pattern.create_for_surface(surf)
    pat:set_extend(cairo.Extend.REPEAT)
    tiles[key] = pat
  end
  cr:save()
  cr:translate(x, y)
  cr:set_source(pat)
  cr:rectangle(0, 0, w, h)
  cr:fill()
  cr:restore()
end

-- pictogram{ size, unit, paint, props, name }: a `unit`-square drawing fitted
-- into a size x size box; paint(self, cr) draws in unit space with the
-- source already set to the `color` property.
function D.pictogram(o)
  local props = { color = o.color or false }
  for k, v in pairs(o.props or {}) do props[k] = v end
  return D.canvas{ name = o.name or "vimado.draw.pictogram", props = props,
    size = function() return o.size, o.size end,
    paint = function(self, cr, w, h)
      local tx, ty, s = G.unit_fit(w, h, o.unit)
      cr:translate(tx, ty)
      cr:scale(s, s)
      cr:set_source(color(self.color))
      o.paint(self, cr)
    end }
end

-- row{ layout, fit, spacing }: a horizontal fixed layout, children `spacing`
-- apart, or placed by vimado itself: layout(self, ctx, width, height) -> placements, as a
-- layout's :layout (the tasklist's overflow plan); fit(self, ctx, width,
-- height) -> w, h when the row's size isn't its children's (the player stack:
-- as tall as its track, not its bar). Clay offers a row no width to plan
-- against (#391), so on somewm it is Clay's own fixed row, `spacing` apart:
-- children shrink to fit, the overflow cut, a row as tall as its tallest
-- child's content, and `layout` / `fit` never run (the tasklist plans on its
-- solved box instead, compat.on_solved, #414).
function D.row(o)
  local l = require("wibox").layout.fixed.horizontal()
  l.spacing = o.spacing or 0
  -- only when given: `l.layout = nil` shadows the fixed layout's own (vimado.api's row, #649)
  if not compat.somewm then
    if o.layout then l.layout = o.layout end
    if o.fit then l.fit = o.fit end
  end
  return l
end

-- label{ font, align, valign, markup }: a one-line text (Pango markup with
-- `markup`, its own colours over the source) a canvas paints (a minimap
-- cell's labels), in the source already set. :draw(cr, ctx, text, x, y, w, h)
-- in the x, y, w, h box (ellipsized), :baseline(ctx, text) -> px under the
-- box's top, :width(ctx, text) -> its natural width in px. On 4.3 a textbox's own draw, ctx the canvas's draw context;
-- somewm's textbox has no draw (Clay draws it), so there a Pango layout set
-- up as 4.3's textbox sets its own up, at ctx.dpi.
local function label(o)
  local align, valign = o.align or "center", o.valign or "center"
  local lgi = require("lgi")
  local Pango = lgi.Pango
  if not compat.somewm then
    local wibox = require("wibox")
    local tb = wibox.widget{ [compat.ALIGN] = align, valign = valign, font = o.font, widget = wibox.widget.textbox }
    local prop = o.markup and "markup" or "text"
    local function set(text) if tb[prop] ~= text then tb[prop] = text end end
    return {
      draw = function(_, cr, ctx, text, x, y, w, h)
        set(text)
        cr:save()
        cr:translate(x, y)
        tb:draw(ctx, cr, w, h)
        cr:restore()
      end,
      baseline = function(_, _, text)
        set(text)
        return tb._private.layout:get_baseline() / Pango.SCALE
      end,
      width = function(_, ctx, text)
        set(text)
        return (tb:fit(ctx, math.huge, math.huge))
      end,
    }
  end
  local PangoCairo = lgi.PangoCairo
  local pctx = PangoCairo.font_map_get_default():create_context()
  local layout = Pango.Layout.new(pctx)
  layout:set_font_description(require("beautiful").get_font(o.font))
  layout:set_ellipsize("END")
  layout:set_wrap("WORD_CHAR")
  layout:set_alignment(align:upper())
  local dpi, last
  local function set(ctx, text)
    if dpi ~= ctx.dpi then
      dpi = ctx.dpi
      PangoCairo.context_set_resolution(pctx, dpi)
      layout:context_changed()
    end
    if last == text then return end
    last = text
    if o.markup then layout:set_markup(text, -1) else layout:set_text(text, -1) end
  end
  return {
    draw = function(_, cr, ctx, text, x, y, w, h)
      set(ctx, text)
      layout.width = Pango.units_from_double(w)
      layout.height = Pango.units_from_double(h)
      PangoCairo.update_layout(cr, layout)
      local _, logical = layout:get_pixel_extents()
      cr:move_to(x, y + G.valign(valign, h, logical.height))
      PangoCairo.show_layout(cr, layout)
    end,
    baseline = function(_, ctx, text)
      set(ctx, text)
      return layout:get_baseline() / Pango.SCALE
    end,
    width = function(_, ctx, text)
      set(ctx, text)
      layout.width, layout.height = -1, -1
      local _, logical = layout:get_pixel_extents()
      return logical.width
    end,
  }
end

-- widths kept per text and dpi (#776): a label paints several texts (a tab's
-- title, its glyph and ×), and measuring one set it on the layout, so each
-- fit and paint shaped them all again. Not baselines: 4.3's depends on the
-- box the last draw gave the layout. Bounded: titles change.
local WIDTHS_MAX = 256
function D.label(o)
  local l = label(o)
  local widths, n = {}, 0
  return {
    draw = l.draw,
    baseline = l.baseline,
    width = function(_, ctx, text)
      local k = tostring(ctx and ctx.dpi) .. "\0" .. text
      local v = widths[k]
      if v == nil then
        if n >= WIDTHS_MAX then widths, n = {}, 0 end
        v = l:width(ctx, text)
        widths[k], n = v, n + 1
      end
      return v
    end,
  }
end

-- centred{ left, title, right, gap, under, name }: [left] title [right], the
-- title centred over the whole box and cut to the room the wider side leaves,
-- `gap` clear of it (G.center; a titlebar's .wm-title-center). under() makes
-- a widget laid below all but `right` (a drag filler, so a click on `right`
-- never also reaches it). :relayout(s) after `left` or `right` changed size.
-- On somewm Clay containers in a stack: the sides with under() between them,
-- over them the title centred in an align ("none" mode) inside a margin as
-- wide as the wider side (measured on s by vimado.measure, here and at
-- :relayout), so Clay compresses a long title to G.center's room.
function D.centred(o)
  local wibox = require("wibox")
  local left, title, right, gap, under = o.left, o.title, o.right, o.gap, o.under
  if compat.somewm then
    local align = wibox.layout.align.horizontal
    -- Clay wraps every text at words and clips only a shape it can't read as
    -- a rounded rectangle (a path from 0, 0 can be): a box from its top right
    -- corner keeps a long title to the first line of its forced height
    local clip = wibox.container.background(title, nil, function(cr, w, h)
      cr:move_to(w, 0); cr:line_to(w, h); cr:line_to(0, h); cr:line_to(0, 0); cr:close_path()
    end)
    clip.forced_height = title.forced_height
    local centre = align(nil, wibox.container.place(clip), nil)
    centre.expand = "none"
    local room = wibox.container.margin(centre)
    local w = wibox.layout.stack(align(left, under(), right), room)
    rawset(w, "relayout", function(_, s)
      local ctx = { screen = s or screen.primary }
      local side = math.max(compat.fit(ctx, left, math.huge, math.huge),
        compat.fit(ctx, right, math.huge, math.huge)) + gap
      room.left, room.right = side, side
    end)
    w:relayout()
    return w
  end
  under = under()
  local base = wibox.widget.base
  local w = base.make_widget(nil, o.name or "vimado.draw.centred")
  function w:fit(_, width, height) return width, height end
  function w:layout(ctx, width, height)
    local lw = compat.fit(ctx, left, width, height, self)
    local rw = compat.fit(ctx, right, width, height, self)
    local tw, th = compat.fit(ctx, title, width, height, self)
    local x, cw = G.center(width, lw, rw, tw, gap)
    return {
      base.place_widget_at(under, 0, 0, math.max(0, width - rw), height),
      base.place_widget_at(left, 0, 0, lw, height),
      base.place_widget_at(title, x, math.floor((height - th) / 2), cw, th),
      base.place_widget_at(right, width - rw, 0, rw, height),
    }
  end
  function w:get_children() return { under, left, title, right } end
  function w:relayout() self:emit_signal("widget::layout_changed") end
  return w
end

-- text{ textbox, height, natural, name }: a textbox in a box of its own that
-- a new text only repaints: as wide as offered, or with `natural` as wide as
-- its text, laid out again only when that width changes (a textbox in a bar
-- lays the whole bar out again on every change, #255). get_text and
-- _private.layout read through to the textbox (vimado_widget_tree). The canvas
-- can't hold it on somewm (no draw context to paint a textbox into a
-- surface): there it is the textbox itself, `height` tall, as Clay solves the
-- whole tree on a change anyway.
function D.text(o)
  local tb, height = o.textbox, o.height
  if compat.somewm then
    tb.forced_height = height
    return tb
  end
  local base = require("wibox.widget.base")
  local w = base.make_widget(nil, o.name or "vimado.draw.text")
  local ctx, last
  local function measure(c) return (compat.fit(c, tb, math.huge, height, w)) end
  function w:fit(c, width)
    if not o.natural then return width, height end
    ctx = c
    last = measure(c)
    return last, height
  end
  function w:draw(c, cr, width, h) tb:draw(c, cr, width, h) end
  function w:get_text() return tb:get_text() end
  w._private.layout = tb._private.layout
  tb:connect_signal("widget::redraw_needed", function() w:emit_signal("widget::redraw_needed") end)
  if o.natural then
    tb:connect_signal("widget::layout_changed", function()
      if not ctx or measure(ctx) ~= last then w:emit_signal("widget::layout_changed") end
    end)
  end
  return w
end

-- runs{ markup, font, align, valign, ellipsize, wrap, forced_height, fg,
-- span, screen, name }: a label whose markup mixes fonts, sizes or weights
-- (#397). On 4.3 it is the textbox those fields make (fg, span, screen and
-- name dropped). somewm's Clay draws a textbox's markup in its first font, so
-- there a canvas paints it with Pango at the screen's dpi, re-rastered when
-- `markup` changes: as wide as its text, or `span` px (a number, or a
-- function read at every raster) where it wraps, ellipsizes and aligns;
-- `forced_height` cuts it to that height (one ellipsized line); text outside
-- a span is in `fg` (default the theme's fg_normal), as a textbox inherits.
-- Single-run labels stay textboxes, which Clay draws itself.
function D.runs(o)
  local wibox = require("wibox")
  if not compat.somewm then
    local args = { widget = wibox.widget.textbox }
    for k, v in pairs(o) do
      if k == "align" then args[compat.ALIGN] = v
      elseif k ~= "fg" and k ~= "span" and k ~= "screen" and k ~= "name" then args[k] = v end
    end
    return wibox.widget(args)
  end
  local lgi = require("lgi")
  local Pango, PangoCairo = lgi.Pango, lgi.PangoCairo
  local beautiful = require("beautiful")
  local pctx = PangoCairo.font_map_get_default():create_context()
  local layout = Pango.Layout.new(pctx)
  layout:set_font_description(beautiful.get_font(o.font))
  -- a textbox's defaults
  layout:set_wrap((o.wrap or "word_char"):upper())
  layout:set_ellipsize((o.ellipsize or "end"):upper())
  layout:set_alignment((o.align or "left"):upper())
  local current = o.markup or ""
  layout:set_markup(current, -1)
  local dpi
  local function units(px) return Pango.units_from_double(px) end
  local function size()
    local s = o.screen and o.screen.valid and o.screen or screen.primary
    if dpi ~= s.dpi then
      dpi = s.dpi
      PangoCairo.context_set_resolution(pctx, dpi)
      layout:context_changed()
    end
    local span = type(o.span) == "function" and o.span() or o.span
    layout.width = span and units(span) or -1
    layout.height = o.forced_height and units(o.forced_height) or -1
    local _, logical = layout:get_pixel_extents()
    -- as wide as the text: align its lines within the widest
    if not span then layout.width = units(logical.width) end
    if current == "" then return 0, 0 end
    return span or logical.width, o.forced_height or logical.height
  end
  local w = D.canvas{ name = o.name or "vimado.draw.runs", screen = o.screen,
    size = size,
    paint = function(_, cr)
      cr:set_source(color(o.fg or beautiful.fg_normal))
      PangoCairo.update_layout(cr, layout)
      cr:move_to(0, 0)
      PangoCairo.show_layout(cr, layout)
    end }
  -- the image within the box Clay gives it, as the textbox's text
  w.halign, w.valign = o.align or "left", o.valign or "center"
  rawset(w, "set_markup", function(self, m)
    m = m or ""
    if m == current then return end
    current = m
    layout:set_markup(m, -1)
    self:redraw()
  end)
  rawset(w, "get_markup", function() return current end)
  rawset(w, "get_text", function() return layout:get_text() end)
  return w
end

-- spark{ n, bar, gap, height, color, heights }: a sparkline of n slots;
-- heights() -> bar heights, oldest first; color a colour or a function read
-- at every paint (the live accent).
function D.spark(o)
  return D.canvas{ name = o.name or "vimado.draw.spark",
    size = function() return G.spark_width(o.n, o.bar, o.gap), o.height end,
    paint = function(_, cr, _, h)
      cr:set_source(color(o.color))
      for _, b in ipairs(G.spark_bars(o.heights(), o.n, o.bar, o.gap, h)) do
        cr:rectangle(b[1], b[2], b[3], b[4])
      end
      cr:fill()
    end }
end

-- bg(wb, spec, flat): a wibox's background, the gears.color gradient `spec`
-- (in the wibox's px), or the colour `flat` when spec is nil. On 4.3 the
-- gradient is the wibox's bg. somewm's Clay hit test stops at a pattern-filled
-- node and skips everything under it (#420: no click reaches the bar's
-- widgets), so there it is painted into a surface the wibox's size, set as
-- its bgimage (Clay passes through that), over `flat`, again on a resize.
local bg_state = setmetatable({}, { __mode = "k" })
function D.bg(wb, spec, flat)
  if not compat.somewm then
    wb.bg = spec and require("gears").color(spec) or flat
    return
  end
  local st = bg_state[wb]
  if not st then
    st = {}
    bg_state[wb] = st
    local function paint()
      if not st.spec or wb.width <= 0 or wb.height <= 0 then wb.bgimage = nil; return end
      local cairo = require("lgi").cairo
      local surf = cairo.ImageSurface(cairo.Format.ARGB32, wb.width, wb.height)
      local cr = cairo.Context(surf)
      cr:set_source(require("gears").color(st.spec))
      cr:paint()
      wb.bgimage = surf
    end
    st.paint = paint
    wb:connect_signal("property::width", paint)
    wb:connect_signal("property::height", paint)
  end
  st.spec = spec
  wb.bg = flat
  st.paint()
end

return D
