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
  local animate = (ai.animate ~= false)
  local ready_rgb = parse_hex((ai.ready or "#5CC2B3"))
  local think_rgb = parse_hex((ai.wibar_dot or ai.fg or "#B488E8"))
  local pulse_rgb = parse_hex((ai.wibar_pulse or ai.fg or "#B488E8"))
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
        cr:set_source_rgb(pulse_rgb.r, pulse_rgb.g, pulse_rgb.b)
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
  local hovered = false
  local label_text = "vimado AI"
  local function label_markup(text)
    local _4_
    if hovered then
      _4_ = (" underline='single' underline_color='" .. (ai.fg or "#B488E8") .. "'")
    else
      _4_ = ""
    end
    return string.format("<span font_desc='monospace 11' foreground='%s'%s>%s</span>", (ai.wibar_fg or "#F2EEE6"), _4_, text)
  end
  local function set_label(text)
    label_text = text
    return label:set_markup(label_markup(text))
  end
  set_label("vimado AI")
  do
    local probe = wibox.widget.textbox()
    local widest = 0
    for _, text in ipairs({"vimado AI", "vimado AI thinking"}) do
      probe:set_markup(label_markup(text))
      local w, _0 = probe:get_preferred_size(1)
      widest = math.max(widest, w)
    end
    label.forced_width = widest
  end
  local inner = wibox.layout.fixed.horizontal()
  inner:add(wibox.container.margin(dot, 0, 4, 0, 0))
  inner:add(wibox.container.margin(sparkle, 0, 4, 0, 0))
  inner:add(label)
  local pill = wibox.container.background(wibox.container.margin(inner, 10, 10, 0, 0))
  local function _6_()
    hovered = true
    return set_label(label_text)
  end
  pill:connect_signal("mouse::enter", _6_)
  local function _7_()
    hovered = false
    return set_label(label_text)
  end
  pill:connect_signal("mouse::leave", _7_)
  local function _8_(_, _0, _1, btn)
    if ((btn == 1) and widget_instance) then
      return widget_instance:toggle()
    else
      return nil
    end
  end
  pill:connect_signal("button::press", _8_)
  local function stop_pulse()
    if pulse_timer then
      pulse_timer:stop()
    else
    end
    pulse_timer = nil
    return nil
  end
  pill.set_thinking = function(_, enabled)
    thinking = enabled
    stop_pulse()
    local function _11_()
      if (enabled and not animate) then
        return "vimado AI thinking"
      else
        return "vimado AI"
      end
    end
    set_label(_11_())
    if (enabled and animate) then
      pulse_on = true
      local function _12_()
        pulse_on = not pulse_on
        return dot:emit_signal("widget::redraw_needed")
      end
      pulse_timer = gears.timer({timeout = 0.7, autostart = true, callback = _12_, call_now = false})
    else
    end
    return dot:emit_signal("widget::redraw_needed")
  end
  local function on_thinking(enabled)
    return pill:set_thinking(enabled)
  end
  awesome.connect_signal("vimado::ai_thinking", on_thinking)
  pill.destroy = function(_)
    awesome.disconnect_signal("vimado::ai_thinking", on_thinking)
    return stop_pulse()
  end
  if (widget_instance and widget_instance._loading) then
    pill:set_thinking(true)
  else
  end
  return pill
end
M.slot = function(undo)
  local slot = wibox.layout.fixed.horizontal()
  local pills = {}
  local function mount(chat)
    if (#pills == 0) then
      local beautiful = require("beautiful")
      local pill = M.create(chat, beautiful.ai)
      table.insert(pills, pill)
      slot:add(pill)
      return awesome.disconnect_signal("vimado::ai_ready", mount)
    else
      return nil
    end
  end
  do
    local loaded = package.loaded["vimado.ai"]
    if (loaded and loaded._chat) then
      mount(loaded._chat)
    else
      awesome.connect_signal("vimado::ai_ready", mount)
    end
  end
  local function _17_()
    awesome.disconnect_signal("vimado::ai_ready", mount)
    for _, p in ipairs(pills) do
      p:destroy()
    end
    return nil
  end
  table.insert(undo, _17_)
  return slot
end
return M
