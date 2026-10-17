-- vimado/ui.lua — small chrome primitives shared by the desk menu and the
-- power dialog (colors_and_type.css .mt-menu / .mt-dialog / .mt-btn / .mt-kbd).
local awful = require("awful")
local wibox = require("wibox")
local gears = require("gears")
local palette = require("vimado.palette")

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
    cr:set_source(gears.color(palette.ink))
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

-- one keycap: bold mono on paper, 1.5px ink border
function U.kbd(text)
  return wibox.widget{
    {
      { text = text, font = palette.fonts.mono_sm, widget = wibox.widget.textbox },
      left = 5, right = 5, top = 1, bottom = 2, widget = wibox.container.margin,
    },
    bg = palette.paper, fg = palette.ink,
    shape = gears.shape.rectangle, shape_border_width = 1.5, shape_border_color = palette.ink,
    widget = wibox.container.background,
  }
end

-- tracked caps (letter_spacing, 1/1024 pt): Pango's extents leave out the
-- spacing, so the box fit() reports ellipsizes the tail. Pin the width with
-- some slack; set_caps re-pins it when the text changes.
function U.set_caps(tb, markup, spacing)
  tb.markup = "<span letter_spacing='" .. (spacing or 1400) .. "'>" .. markup .. "</span>"
  tb.forced_width = nil
  local w = tb:get_preferred_size(awful.screen.focused())
  tb.forced_width = w + math.ceil(#tb.text * 1.5)
end

function U.caps(markup, font, spacing)
  local tb = wibox.widget{ font = font or palette.fonts.mono, widget = wibox.widget.textbox }
  U.set_caps(tb, markup, spacing)
  return tb
end

-- escape text for Pango markup
function U.esc(s) return gears.string.xml_escape(s) end

return U
