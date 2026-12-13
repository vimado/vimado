local wibox = require("wibox")
local gears = require("gears")
local compat = require("vimado.compat")
local draw = require("vimado.draw")
local M = {}
M.create = function(widget_instance, theme_ai)
  local ai = (theme_ai or {fg = "#B488E8", ready = "#5CC2B3", surface = "#22262B"})
  local animate = (ai.animate ~= false)
  local ready = (ai.ready or "#5CC2B3")
  local think = (ai.wibar_dot or ai.fg or "#B488E8")
  local pulse = (ai.wibar_pulse or ai.fg or "#B488E8")
  local dot = draw.dot({name = "vimado.ai.pill", size = 5, color = ready})
  local pulse_timer = nil
  local sparkle = wibox.widget.textbox()
  sparkle:set_markup(string.format("<span foreground='%s'>\226\156\166</span>", (ai.fg or "#B488E8")))
  local label = wibox.widget.textbox()
  local hovered = false
  local label_text = "vimado AI"
  local function label_markup(text)
    local _1_
    if hovered then
      _1_ = (" underline='single' underline_color='" .. (ai.fg or "#B488E8") .. "'")
    else
      _1_ = ""
    end
    return string.format("<span font_desc='monospace 11' foreground='%s'%s>%s</span>", (ai.wibar_fg or "#F2EEE6"), _1_, text)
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
      local w, _0 = compat.preferred_size(probe, screen[1])
      widest = math.max(widest, w)
    end
    label.forced_width = widest
  end
  local inner = wibox.layout.fixed.horizontal()
  inner:add(wibox.container.margin(wibox.container.place(dot), 0, 4, 0, 0))
  inner:add(wibox.container.margin(sparkle, 0, 4, 0, 0))
  inner:add(label)
  local pill = wibox.container.background(wibox.container.margin(inner, 10, 10, 0, 0))
  local function _3_()
    hovered = true
    return set_label(label_text)
  end
  pill:connect_signal("mouse::enter", _3_)
  local function _4_()
    hovered = false
    return set_label(label_text)
  end
  pill:connect_signal("mouse::leave", _4_)
  local function _5_(_, _0, _1, btn)
    if ((btn == 1) and widget_instance) then
      return widget_instance:toggle()
    else
      return nil
    end
  end
  pill:connect_signal("button::press", _5_)
  local function stop_pulse()
    if pulse_timer then
      pulse_timer:stop()
    else
    end
    pulse_timer = nil
    return nil
  end
  pill.set_thinking = function(_, enabled)
    stop_pulse()
    if enabled then
      dot.color = think
    else
      dot.color = ready
    end
    local function _9_()
      if (enabled and not animate) then
        return "vimado AI thinking"
      else
        return "vimado AI"
      end
    end
    set_label(_9_())
    if (enabled and animate) then
      local function _10_()
        if (dot.color == think) then
          dot.color = pulse
        else
          dot.color = think
        end
        return nil
      end
      pulse_timer = gears.timer({timeout = 0.7, autostart = true, callback = _10_, call_now = false})
      return nil
    else
      return nil
    end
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
  local function _16_()
    awesome.disconnect_signal("vimado::ai_ready", mount)
    for _, p in ipairs(pills) do
      p:destroy()
    end
    return nil
  end
  table.insert(undo, _16_)
  return slot
end
return M
