local wibox = require("wibox")
local gears = require("gears")
local M = {}
local function parse_hex(color)
  local rh, gh, bh = (color or ""):match("^#(%x%x)(%x%x)(%x%x)$")
  if rh then
    return {r = (tonumber(rh, 16) / 255), g = (tonumber(gh, 16) / 255), b = (tonumber(bh, 16) / 255)}
  else
    return {r = 0.706, g = 0.533, b = 0.91}
  end
end
M.create = function(widget_instance, theme_ai)
  local ai = (theme_ai or {fg = "#B488E8", ready = "#5CC2B3", surface = "#22262B"})
  local ready_rgb = parse_hex((ai.ready or "#5CC2B3"))
  local think_rgb = parse_hex((ai.fg or "#B488E8"))
  local dot = wibox.widget.base.make_widget()
  local thinking = false
  local pulse_on = true
  local pulse_timer = nil
  dot.draw = function(_, _context, cr, w, h)
    cr:arc((w / 2), (h / 2), 2.5, 0, (2 * math.pi))
    if thinking then
      if pulse_on then
        cr:set_source_rgb(think_rgb.r, think_rgb.g, think_rgb.b)
      else
        cr:set_source_rgba(think_rgb.r, think_rgb.g, think_rgb.b, 0.4)
      end
    else
      cr:set_source_rgb(ready_rgb.r, ready_rgb.g, ready_rgb.b)
    end
    return cr:fill()
  end
  dot.fit = function(_, _0, _1, _2)
    return 5, 5
  end
  local sparkle = wibox.widget.textbox()
  sparkle:set_markup(string.format("<span foreground='%s'>\226\156\166</span>", (ai.fg or "#B488E8")))
  local label = wibox.widget.textbox()
  label:set_markup(string.format("<span font_desc='monospace 11' foreground='%s'>vimado AI</span>", (ai.fg or "#B488E8")))
  local inner = wibox.layout.fixed.horizontal()
  inner:add(wibox.container.margin(dot, 0, 4, 0, 0))
  inner:add(wibox.container.margin(sparkle, 0, 4, 0, 0))
  inner:add(label)
  local pill = wibox.container.background(wibox.container.margin(inner, 10, 10, 0, 0))
  local function _4_()
    pill.bg = (ai.surface or "#22262B")
    return nil
  end
  pill:connect_signal("mouse::enter", _4_)
  local function _5_()
    pill.bg = nil
    return nil
  end
  pill:connect_signal("mouse::leave", _5_)
  local function _6_(_, _0, _1, btn)
    if ((btn == 1) and widget_instance) then
      return widget_instance:toggle()
    else
      return nil
    end
  end
  pill:connect_signal("button::press", _6_)
  pill.set_thinking = function(_, enabled)
    thinking = enabled
    if enabled then
      pulse_on = true
      if pulse_timer then
        pulse_timer:stop()
        pulse_timer = nil
      else
      end
      local function _9_()
        pulse_on = not pulse_on
        return dot:emit_signal("widget::redraw_needed")
      end
      pulse_timer = gears.timer({timeout = 0.7, autostart = true, callback = _9_, call_now = false})
    else
      if pulse_timer then
        pulse_timer:stop()
      else
      end
      pulse_timer = nil
    end
    return dot:emit_signal("widget::redraw_needed")
  end
  return pill
end
return M
