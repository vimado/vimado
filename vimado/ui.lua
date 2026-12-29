-- vimado/ui.lua — small chrome primitives shared by the desk menu and the
-- power dialog (colors_and_type.css .mt-menu / .mt-dialog / .mt-btn / .mt-kbd).
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local cairo = require("lgi").cairo
local palette = require("vimado.palette")
local pictograms = require("vimado.pictograms")
local compat = require("vimado.compat")
local draw = require("vimado.draw")
local capscache = require("vimado.capscache")
local skin = require("vimado.skin")

local U = {}

-- hard offset shadow (CSS `box-shadow: Npx Npx 0 ink`): an ink block shifted
-- by `off` under the child; vimado.draw paints it on either backend. The
-- wibox needs room for it, so the corners it leaves show what's behind.
function U.hard_shadow(child, off)
  -- read at paint time, as before the port (palette.apply swaps the roles)
  return draw.box(child, off, function() return palette.role.fg_1 end)
end

-- a tooltip in the skin's look (.wm-tooltip-tip, the gutter's number tip and
-- the agent cell's): manga an ink block, nahui a raised surface with rounded
-- corners. opts go to awful.tooltip (objects, timer_function, mode ...)
function U.tooltip(opts)
  local manga = palette.skin == "manga"
  local role = palette.role
  local t = {
    font = manga and palette.fonts.mono_sm or palette.fonts.shell_sm,
    bg = manga and role.fg_1 or role.surface_4, fg = manga and role.bg or role.fg_1,
    border_color = manga and role.fg_1 or role.border_raised, border_width = palette.dpx(1),
    shape = (not manga) and function(cr, w, h) gears.shape.rounded_rect(cr, w, h, palette.dpx(4)) end or nil,
    margin_leftright = palette.px(9), margin_topbottom = palette.px(4) }
  for k, v in pairs(opts) do t[k] = v end
  return awful.tooltip(t)
end

-- swap bg/fg on hover; `on_hover(hot)` lets callers recolor inner markup
function U.hover(bgw, normal, hot, on_hover)
  local function paint(h)
    local c = h and hot or normal
    bgw.bg, bgw.fg = c.bg, c.fg
    if on_hover then on_hover(h) end
  end
  bgw:connect_signal("mouse::enter", function() paint(true) end)
  bgw:connect_signal("mouse::leave", function() paint(false) end)
  paint(false)
  return paint
end

-- one keycap (.mt-kbd): bold 11px mono on paper, padding 3/6/4, 1.5px ink
-- border and a 1.5px hard shadow. The 12px text box stands in for CSS
-- line-height 1 (Pango's own line is ~15px and would stretch the row).
-- U.KBD() holds its metrics: the palette's canvas rows draw the same cap (#578).
-- nahui's .wm-kbd: surface-2 under fg-2, a 1px border with a 2px bottom, r-1
-- corners, no shadow, 20px tall and at least as wide.
function U.KBD()
  local cs = palette.metrics.chrome_scale
  return { font = palette.fonts.mono_sm, text_h = palette.px(12), left = palette.px(6), right = palette.px(6),
    top = palette.px(3), bottom = palette.px(4), border = 1.5 * cs, shadow = 1.5 * cs }
end

local function kbd_nahui(text)
  local role, px = palette.role, palette.px
  local line = palette.over(palette.theme, "border_default", role.surface_2)
  local label = draw.label{ font = palette.fonts.mono_sm, markup = true }
  local markup = "<span foreground='" .. role.fg_2 .. "'>" .. U.esc(text) .. "</span>"
  local bw, h = px(1), px(20)
  local function rounded(cr, w, bh) gears.shape.rounded_rect(cr, w, bh, px(4)) end
  return wibox.widget{ draw.canvas{ name = "vimado.ui.kbd",
    size = function()
      local s = awful.screen.focused()
      return math.max(px(20), label:width({ dpi = s and s.dpi or 96 }, markup) + 2 * px(6)), h
    end,
    paint = function(_, cr, w, _, ctx)
      cr:set_source(gears.color(line))
      rounded(cr, w, h)
      cr:fill()
      cr:save()
      cr:translate(bw, bw)
      cr:set_source(gears.color(role.surface_2))
      rounded(cr, w - 2 * bw, h - bw - px(2))
      cr:fill()
      cr:restore()
      label:draw(cr, ctx, markup, 0, 0, w, h - px(1))
    end }, valign = "center", widget = wibox.container.place }
end

function U.kbd(text)
  if palette.skin == "nahui" then return kbd_nahui(text) end
  local k = U.KBD()
  return U.hard_shadow(wibox.widget{
    {
      { text = text, font = k.font, forced_height = k.text_h, widget = wibox.widget.textbox },
      left = k.left, right = k.right, top = k.top, bottom = k.bottom, widget = wibox.container.margin,
    },
    bg = palette.role.bg, fg = palette.role.fg_1,
    shape = gears.shape.rectangle, [compat.BORDER_W] = k.border, [compat.BORDER_C] = palette.role.border_default,
    widget = wibox.container.background,
  }, k.shadow)
end

-- tracked caps (letter_spacing, 1/1024 pt): Pango's extents leave out the
-- spacing, so the box fit() reports ellipsizes the tail. Pin the width with
-- some slack; set_caps re-pins it when the text changes.
-- Memoized (#523): an unchanged markup/spacing/font skips the update, and a
-- measured width is reused per (font, dpi, spacing, markup).
local widths = capscache.new()
function U.set_caps(tb, markup, spacing)
  spacing = spacing or 1400
  local s = awful.screen.focused()
  local key = capscache.key(tb.font, s and s.dpi, spacing, markup)
  if tb._vimado_caps == key then return end
  local w = widths.get(key)
  tb.markup = "<span letter_spacing='" .. spacing .. "'>" .. markup .. "</span>"
  if not w then
    tb.forced_width = nil
    w = compat.preferred_size(tb, s)
    widths.put(key, w)
  end
  tb.forced_width = w + math.ceil(#tb.text * 1.5)
  tb._vimado_caps = key
end

function U.caps(markup, font, spacing)
  local tb = wibox.widget{ font = font or palette.fonts.mono, widget = wibox.widget.textbox }
  U.set_caps(tb, markup, spacing)
  return tb
end

-- CSS `1px dashed` as a paint source: 3px on, 3px off, repeating along x
-- (bottom rules) or y (right rules). Give it to a margin container's
-- `color` and its border edges come out dashed.
function U.dash(color, vertical)
  local w, h = vertical and 1 or 6, vertical and 6 or 1
  local surf = cairo.ImageSurface(cairo.Format.ARGB32, w, h)
  local cr = cairo.Context(surf)
  cr:set_source(gears.color(color))
  cr:rectangle(0, 0, vertical and 1 or 3, vertical and 3 or 1)
  cr:fill()
  local pat = cairo.SurfacePattern(surf)
  pat:set_extend(cairo.Extend.REPEAT)
  return pat
end

-- a gutter rule's paint source: dashed in manga, a solid colour in nahui
-- (--wm-aux-rule-style)
function U.rule(color, vertical)
  if skin.traits[palette.skin].gutter_dashed then return U.dash(color, vertical) end
  return color
end

-- a vimado.pictograms layout outline, drawn rather than loaded so one widget
-- recolours per state: set .shapes (pictograms.shapes[name]) and .color.
-- size: the box in px; line: stroke width in the 28-unit shape space.
function U.pictogram(size, line)
  return draw.pictogram{ size = size, unit = pictograms.size, name = "vimado.ui.pictogram",
    color = palette.ink_2, props = { shapes = {} },
    paint = function(self, cr)
      cr:set_line_width(line)
      for _, op in ipairs(self.shapes) do
        if op[1] == "rect" then
          cr:rectangle(op[2], op[3], op[4], op[5])
        else
          cr:move_to(op[2], op[3])
          for i = 4, #op, 2 do cr:line_to(op[i], op[i + 1]) end
        end
        cr:stroke()
      end
    end }
end

-- escape text for Pango markup
function U.esc(s) return gears.string.xml_escape(s) end

return U
