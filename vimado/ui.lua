-- vimado/ui.lua — small chrome primitives shared by the desk menu and the
-- power dialog (colors_and_type.css .mt-menu / .mt-dialog / .mt-btn / .mt-kbd).
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local cairo = require("lgi").cairo
local palette = require("vimado.palette")
local pictograms = require("vimado.pictograms")
local compat = require("vimado.compat")

local U = {}

-- hard offset shadow (CSS `box-shadow: Npx Npx 0 ink`): paints an ink block
-- shifted by `off` under the child. The wibox needs room for it, so the
-- corners it leaves show what's behind (pseudo-transparency without a
-- compositor: the wallpaper).
function U.hard_shadow(child, off)
  local w = wibox.widget.base.make_widget(nil, nil, { enable_properties = true })
  function w:fit(ctx, width, height)
    local cw, ch = wibox.widget.base.fit_widget(self, ctx, child, width - off, height - off)
    return cw + off, ch + off
  end
  function w:layout(_, width, height)
    return { wibox.widget.base.place_widget_at(child, 0, 0, width - off, height - off) }
  end
  function w:draw(_, cr, width, height)
    cr:set_source(gears.color(palette.role.fg_1))
    cr:rectangle(off, off, width - off, height - off)
    cr:fill()
  end
  return w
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
function U.kbd(text)
  return U.hard_shadow(wibox.widget{
    {
      { text = text, font = palette.fonts.mono_sm, forced_height = palette.px(12), widget = wibox.widget.textbox },
      left = palette.px(6), right = palette.px(6), top = palette.px(3), bottom = palette.px(4), widget = wibox.container.margin,
    },
    bg = palette.role.bg, fg = palette.role.fg_1,
    shape = gears.shape.rectangle, shape_border_width = 1.5 * palette.metrics.chrome_scale, shape_border_color = palette.role.border_default,
    widget = wibox.container.background,
  }, 1.5 * palette.metrics.chrome_scale)
end

-- tracked caps (letter_spacing, 1/1024 pt): Pango's extents leave out the
-- spacing, so the box fit() reports ellipsizes the tail. Pin the width with
-- some slack; set_caps re-pins it when the text changes.
function U.set_caps(tb, markup, spacing)
  tb.markup = "<span letter_spacing='" .. (spacing or 1400) .. "'>" .. markup .. "</span>"
  tb.forced_width = nil
  local w = compat.preferred_size(tb, awful.screen.focused())
  tb.forced_width = w + math.ceil(#tb.text * 1.5)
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

-- a vimado.pictograms layout outline, drawn rather than loaded so one widget
-- recolours per state: set .shapes (pictograms.shapes[name]) and .color.
-- size: the box in px; line: stroke width in the 28-unit shape space.
function U.pictogram(size, line)
  local unit = pictograms.size
  local w = wibox.widget.base.make_widget(nil, nil, { enable_properties = true })
  w.color, w.shapes = palette.ink_2, {}
  function w:fit() return size, size end
  function w:draw(_, cr)
    cr:scale(size / unit, size / unit)
    cr:set_source(gears.color(self.color))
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
  end
  return w
end

-- escape text for Pango markup
function U.esc(s) return gears.string.xml_escape(s) end

return U
