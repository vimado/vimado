-- vimado/ai/wibar_pill.lua — vimado AI in the bar: a state dot, the ✦ and the
-- label; a click toggles the chat. Runtime.
local wibox = require("wibox")
local gears = require("gears")
local compat = require("vimado.compat")
local draw = require("vimado.draw")
local inks = require("vimado.ai.inks")
local palette = require("vimado.palette")
local px = palette.px

local M = {}

local IDLE, THINKING = "vimado AI", "vimado AI thinking"

function M.create(chat, theme_ai)
  local ai = inks(theme_ai)
  -- manga holds the pulse still and says it in words; only nahui animates
  local animate = ai.animate ~= false
  local think, pulse = ai.wibar_dot or ai.fg, ai.wibar_pulse or ai.fg

  -- its colour is the state: ready, or the pulse's (#396)
  local dot = draw.dot({ name = "vimado.ai.pill", size = px(5), color = ai.ready })

  local sparkle = wibox.widget.textbox()
  sparkle:set_markup(("<span foreground='%s'>✦</span>"):format(ai.fg))

  local label = wibox.widget.textbox()
  local hovered, text = false, IDLE
  -- the word is wibar_fg on the bar: ai ink on the pale manga bar is 1.8-3.2:1
  -- (spec/theme_ai_spec.lua). The sparkle and dot carry the ai ink. Hover is an
  -- ai-ink underline: ai_surface / ai_soft are dark there and would hide the word.
  local function markup(words)
    local line = hovered and (" underline='single' underline_color='%s'"):format(ai.fg) or ""
    return ("<span font_desc='%s' foreground='%s'%s>%s</span>"):format(palette.fonts.mono_xs, ai.wibar_fg, line, words)
  end
  local function render() label:set_markup(markup(text)) end
  render()

  -- only manga swaps in the words: reserve the wider label's width there, so the
  -- right-hand wibar block does not jitter. nahui never shows them (#495).
  if not animate then
    local probe, widest = wibox.widget.textbox(), 0
    for _, words in ipairs({ IDLE, THINKING }) do
      probe:set_markup(markup(words))
      widest = math.max(widest, (compat.preferred_size(probe, screen[1])))
    end
    label.forced_width = widest
  end

  local margin = wibox.container.margin
  local row = wibox.layout.fixed.horizontal()
  -- place centres it on somewm too, where Clay sets an image at the top
  row:add(margin(wibox.container.place(dot), 0, px(4), 0, 0))
  row:add(margin(sparkle, 0, px(4), 0, 0))
  row:add(label)
  -- .wm-ai-pill: a 1px ai-border rule on its left, then 8px padding
  local rule = wibox.container.background(wibox.widget.textbox(), ai.border)
  rule.forced_width = px(1)
  local box = wibox.layout.fixed.horizontal()
  box:add(rule)
  box:add(margin(row, px(8), px(8), 0, 0))
  local pill = wibox.container.background(box)

  local function hover(on)
    hovered = on
    render()
  end
  pill:connect_signal("mouse::enter", function() hover(true) end)
  pill:connect_signal("mouse::leave", function() hover(false) end)
  pill:connect_signal("button::press", function(_, _, _, button)
    if button == 1 and chat then chat:toggle() end
  end)

  local timer
  local function stop_pulse()
    if timer then timer:stop() end
    timer = nil
  end

  function pill:set_thinking(on)
    stop_pulse()
    dot.color = on and think or ai.ready
    text = on and not animate and THINKING or IDLE
    render()
    if not (on and animate) then return end
    timer = gears.timer({ timeout = 0.7, call_now = false, autostart = true, callback = function()
      dot.color = dot.color == think and pulse or think
    end })
  end

  -- the chat announces its state on the bus, so every screen's pill follows
  local function on_thinking(on) pill:set_thinking(on) end
  awesome.connect_signal("vimado::ai_thinking", on_thinking)
  function pill:destroy()
    awesome.disconnect_signal("vimado::ai_thinking", on_thinking)
    stop_pulse()
  end

  -- a pill mounted mid-request (new screen, wibar rebuilt after RandR) starts
  -- in the chat's current state, not "ready"
  if chat and chat._loading then pill:set_thinking(true) end
  return pill
end

-- an empty slot for the wibar's right group, filled once the chat exists
-- (wibar.setup runs before vimado.ai.setup). `undo` gets the cleanup, run when
-- the screen is removed.
function M.slot(undo)
  local slot = wibox.layout.fixed.horizontal()
  local pill
  local function mount(chat)
    if pill then return end
    pill = M.create(chat, require("beautiful").ai)
    slot:add(pill)
    awesome.disconnect_signal("vimado::ai_ready", mount)
  end
  local loaded = package.loaded["vimado.ai"]
  if loaded and loaded._chat then
    mount(loaded._chat)
  else
    awesome.connect_signal("vimado::ai_ready", mount)
  end
  undo[#undo + 1] = function()
    awesome.disconnect_signal("vimado::ai_ready", mount)
    if pill then pill:destroy() end
  end
  return slot
end

return M
