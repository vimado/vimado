-- vimado/ai/widget.lua — the "full" chat: a floating panel with the messages, a
-- strip of auto-tags and the prompt (docs/ai.md). Runtime.
local wibox = require("wibox")
local T = require("vimado.skin").t
local awful = require("awful")
local gears = require("gears")
local draw = require("vimado.draw")
local palette = require("vimado.palette")
local inks = require("vimado.ai.inks")
local prompt = require("vimado.ai.prompt")
local compat = require("vimado.compat")
local px = palette.px

local M = {}

local VISIBLE_LINES = 15 -- messages shown at the bottom of the log
local SCROLL_STEP = 5    -- and how many more Page Up brings in
local DOTS = { ".  ", ".. ", "..." }

---- colours -----------------------------------------------------------------

local function colors()
  local beautiful, fallback = require("beautiful"), palette.ai_fallback
  if beautiful.ai == nil then
    gears.debug.print_warning(
      "vimado AI: beautiful.ai not set — widget colors will use Nahui fallbacks")
  end
  local ai = inks(beautiful.ai)
  return {
    -- the card: surface-2 window (ai.window), ai-border frame, surface-3 head
    bg = ai.window,
    -- fg_normal: text on bg_normal; fg_focus is text on bg_focus, and vimado's
    -- themes invert it, so it matched bg and hid every message (#383)
    fg = beautiful.fg_normal or fallback.fg,
    fg2 = ai.fg2,
    fg3 = ai.fg3,
    user_bg = ai.user_bg,
    user_fg = ai.user_fg,
    error_fg = beautiful.border_urgent or fallback.error_fg,
    -- never border_focus: that is the system accent
    border = ai.border,
    code_bg = beautiful.bg_minimize or fallback.code_bg,
    ai = ai,
  }
end
M._colors = colors -- for the specs

---- widgets -----------------------------------------------------------------

local function esc(text) return gears.string.xml_escape(tostring(text)) end

local function colored(color, text)
  return ('<span foreground="%s">%s</span>'):format(color, esc(text))
end

local function label(markup)
  local w = wibox.widget.textbox()
  if markup then w:set_markup(markup) end
  return w
end

local function row(...)
  local l = wibox.layout.fixed.horizontal()
  for _, w in ipairs({ ... }) do l:add(w) end
  return l
end

-- margins in px literals, as wibox.container.margin: left, right, top, bottom.
-- palette.px never goes below 1, so a 0 stays out of it.
local function pad(w, left, right, top, bottom)
  local function m(n) return n == 0 and 0 or px(n) end
  return wibox.container.margin(w, m(left), m(right), m(top), m(bottom))
end

-- place centres it on somewm too, where Clay sets an image at the top
local function centred(w) return wibox.container.place(w) end

-- awesome 4.3's separator fits to all it is offered: in a fixed.vertical it
-- takes the remaining height and squeezes the chat body to 0 px (#383)
local function hrule(color)
  return wibox.widget({ widget = wibox.widget.separator, orientation = "horizontal", forced_height = px(1),
    color = color, span_ratio = 1 })
end

-- a 1px outlined box (the card's thinking box, send button, input field);
-- round: the skin's chip / control radius, square in manga
local function outlined(w, fill, line, round)
  local b = wibox.container.background(w, fill)
  b.shape = round and gears.shape.rounded_bar or gears.shape.rectangle
  b[compat.BORDER_W] = px(1)
  b[compat.BORDER_C] = line
  return b
end

local function disc(cr) cr:arc(10, 10, 9, 0, 2 * math.pi) end

-- who speaks, on a 20-unit square: a U, the ✦, or a plain disc for an error
local AVATARS = {
  user = function(C, cr)
    disc(cr)
    cr:set_source(gears.color(C.user_bg))
    cr:fill()
    cr:set_source(gears.color(C.user_fg))
    cr:select_font_face("sans-serif", 0, 1)
    cr:set_font_size(10)
    cr:move_to(6.5, 14)
    cr:show_text("U")
  end,
  assistant = function(C, cr)
    disc(cr)
    cr:set_source(gears.color(C.ai.soft))
    cr:fill_preserve()
    cr:set_source(gears.color(C.ai.fg))
    cr:set_line_width(1)
    cr:stroke()
    cr:move_to(10, 6)
    for _, p in ipairs({ { 11.5, 8.5 }, { 14, 10 }, { 11.5, 11.5 }, { 10, 14 }, { 8.5, 11.5 }, { 6, 10 }, { 8.5, 8.5 } }) do
      cr:line_to(p[1], p[2])
    end
    cr:close_path()
    cr:fill()
  end,
  error = function(_, cr)
    disc(cr)
    cr:fill()
  end,
}

local function avatar(C, role)
  local paint = AVATARS[role] or AVATARS.error
  return draw.pictogram({ name = "vimado.ai.avatar", size = px(20), unit = 20,
    color = role == "user" and C.user_fg or C.error_fg,
    paint = function(_, cr) paint(C, cr) end })
end

local function message_row(C, role, text)
  local words = label()
  words.wrap = "word"
  if role == "code" then
    words:set_markup(('<span font_desc="%s" background="%s">%s</span>'):format(palette.fonts.mono, C.code_bg, esc(text)))
    return pad(words, 4, 4, 2, 2)
  end
  words:set_markup(role == "error" and colored(C.error_fg, text) or esc(text))
  return row(pad(centred(avatar(C, role)), 4, 4, 2, 2), pad(words, 0, 4, 2, 2))
end

local function tag_chip(C, tag)
  local dot = draw.dot({ name = "vimado.ai.tag", size = px(5), color = C.ai.tag_colors[tag.color] or C.ai.tag_colors[1] })
  local name = label()
  name:set_text(("%d · %s"):format(tag.n, tag.name))
  local chip = row(pad(centred(dot), 4, 2, 0, 0), name)
  if tag.ai_managed then chip:add(label(colored(C.ai.fg, " ✦"))) end
  return pad(chip, 4, 4, 2, 2)
end

---- the chat ----------------------------------------------------------------

local Chat = {}
Chat.__index = Chat

function Chat:_render_hint(state)
  local kb = self._cfg.keybinding
  self._hint:set_markup(("<span font_desc='%s' foreground='%s' alpha='75%%'>%s+%s · %s</span>"):format(
    palette.fonts.mono, self._colors.ai.head_fg, kb[1], kb[2], state))
end

function Chat:_render_log()
  local log, msgs = self._chat_layout, self._messages
  log:reset()
  for i = math.max(1, #msgs - VISIBLE_LINES - self._scroll_offset + 1), #msgs do
    log:add(message_row(self._colors, msgs[i].role, msgs[i].text))
  end
  if self._loading then log:add(self._thinking_row) end
end

function Chat:_scroll(by)
  local max = math.max(0, #self._messages - VISIBLE_LINES)
  self._scroll_offset = math.max(0, math.min(max, self._scroll_offset + by))
  self:_render_log()
end

function Chat:add_message(role, text)
  self._messages[#self._messages + 1] = { role = role, text = text }
  self._scroll_offset = 0
  self:_render_log()
end

function Chat:clear()
  self._messages = {}
  self._scroll_offset = 0
  self:_render_log()
end

function Chat:_stop_dots()
  if self._dots_timer then self._dots_timer:stop() end
  self._dots_timer = nil
end

-- manga holds the dots still ("thinking..." says it); nahui bounces them
function Chat:_set_dots(frame)
  self._dots:set_markup(("<span font_desc='%s' foreground='%s'>%s</span>"):format(
    palette.fonts.mono, self._colors.ai.fg, DOTS[frame]))
end

function Chat:_start_dots()
  if self._colors.ai.animate == false then return self:_set_dots(#DOTS) end
  local frame = 1
  self:_set_dots(frame)
  self._dots_timer = gears.timer({ timeout = 0.4, call_now = false, autostart = true, callback = function()
    frame = frame % #DOTS + 1
    self:_set_dots(frame)
  end })
end

function Chat:set_thinking(on)
  local C = self._colors
  self._loading = on
  awesome.emit_signal("vimado::ai_thinking", on)
  self:_stop_dots()
  if on then self:_start_dots() end
  self:_render_hint(on and "thinking" or "ready")
  self._status_dot.color = on and C.ai.fg or C.ai.ready
  self:_placeholder_update()
  self:_render_log()
end

function Chat:set_loading(on) self:set_thinking(on) end

-- tags: { { n, name, color = 1..6, ai_managed }, ... }
function Chat:set_tags(tags)
  self._tags = tags or {}
  self._tag_strip:reset()
  if #self._tags == 0 then return end
  self._tag_strip:add(pad(label(
    ("<span font_size='9000' letter_spacing='500' foreground='%s'>auto-tags</span>"):format(self._colors.ai.surface)),
    8, 8, 2, 2))
  for _, tag in ipairs(self._tags) do self._tag_strip:add(tag_chip(self._colors, tag)) end
end

function Chat:show()
  self._wibox.visible = true
  self._visible = true
  self:_start_prompt()
end

function Chat:hide()
  self._wibox.visible = false
  self._visible = false
end

function Chat:toggle()
  if self._visible then self:hide() else self:show() end
end

function Chat:prompt_confirm(question, on_yes, on_no)
  self:add_message("assistant", question .. "  [y/n]")
  self._confirming = true
  self._confirm_cb = { yes = on_yes, no = on_no }
  self:_start_prompt()
end

-- the input's hint shows while the line is empty: awful.prompt draws the
-- prompt, then the text, then the caret as a space, so empty = only those
function Chat:_placeholder_update()
  local typed = (self._prompt_box.text or ""):gsub("^%s*✦", ""):gsub("%s+", "")
  self._placeholder.visible = typed == "" and not self._confirming
end

function Chat:_start_prompt()
  self._placeholder.visible = not self._confirming
  local cursor = { bg = self._colors.ai.fg, fg = self._colors.ai.on_ai }
  if self._confirming then
    return prompt.confirm(self, self._prompt_box, function(yes)
      local cbs = self._confirm_cb or {}
      self._confirming, self._confirm_cb = false, nil
      local cb = cbs.no
      if yes then cb = cbs.yes end
      if cb then cb() end
    end, cursor)
  end
  prompt.ask(self, {
    prompt = self._cfg.widget.prompt or ("<span foreground='%s'>✦</span> "):format(self._colors.ai.fg),
    textbox = self._prompt_box,
    cursor = cursor,
    on_escape = function() self:hide() end,
    keypressed = function(_, key)
      gears.timer.delayed_call(function() self:_placeholder_update() end)
      if key == "Escape" then
        self:hide()
      elseif key == "Prior" then
        self:_scroll(SCROLL_STEP)
      elseif key == "Next" then
        self:_scroll(-SCROLL_STEP)
      end
    end,
  })
end

---- construction ------------------------------------------------------------

-- status dot, ✦, title | key and state, close
function Chat:_header()
  local C = self._colors
  self._status_dot = draw.dot({ name = "vimado.ai.status", size = px(8), color = C.ai.ready })
  self._hint = label()
  self:_render_hint("ready")
  local title, close = label(), label()
  title:set_text("vimado AI")
  close:set_text("×")
  close:connect_signal("button::press", function(_, _, _, button)
    if button == 1 then self:hide() end
  end)
  local bar = wibox.layout.align.horizontal()
  title:set_markup(("<span font_weight='bold'>vimado AI</span>"))
  bar:set_first(pad(row(
    pad(centred(self._status_dot), 8, 4, 3, 3),
    pad(label(("<span foreground='%s'>✦</span>"):format(C.ai.fg)), 0, 4, 0, 0),
    title), 0, 0, 4, 4))
  bar:set_third(pad(row(pad(self._hint, 0, 8, 0, 0), pad(close, 0, 8, 0, 0)), 0, 0, 4, 4))
  -- the head's own ground (surface-3; manga: ink) over the chat's surface-2
  local head = wibox.container.background(bar, C.ai.head_bg, gears.shape.rectangle)
  head.fg = C.ai.head_fg
  return head
end

function M.create(cfg)
  local C = colors()
  local width, height = cfg.widget.width, cfg.widget.height
  local self = setmetatable({
    _cfg = cfg,
    _colors = C,
    _messages = {},
    _tags = {},
    _scroll_offset = 0,
    _visible = false,
    _loading = false,
    _confirming = false,
    _chat_layout = wibox.layout.fixed.vertical(),
    _tag_strip = wibox.layout.fixed.horizontal(),
    _prompt_box = wibox.widget.textbox(),
    _dots = wibox.widget.textbox(),
    -- vimado.ai.setup puts its own in
    _on_input_cb = function() end,
    _on_clear_cb = function() end,
  }, Chat)
  -- the card's .wm-thinking: ai-surface ground, ai-border outline, ai mono text
  local mono = function(color, text)
    return ("<span font_desc='%s' foreground='%s'>%s</span>"):format(palette.fonts.mono, color, esc(text))
  end
  self._thinking_row = pad(outlined(pad(row(self._dots,
    pad(label(mono(C.ai.fg, T("ai_thinking"))), 8, 0, 0, 0)), 10, 10, 6, 6), C.ai.surface, C.ai.border,
    C.ai.chip_round), 4, 4, 2, 2)
  local hint = label(("<span foreground='%s'>%s</span>"):format(C.fg3, esc(T("ai_placeholder"))))
  -- it starts after the prompt's ✦ and the caret, which draw over the same box
  self._placeholder = pad(hint, 21, 0, 0, 0)
  local send = outlined(pad(centred(label(("<span foreground='%s'>%s</span>"):format(C.ai.fg, esc(T("ai_send"))))),
    7, 7, 3, 3), C.ai.soft, C.ai.border, C.ai.chip_round)
  -- the field is the prompt textbox with the hint stacked under it
  local field = outlined(pad(wibox.widget({ self._prompt_box, self._placeholder, layout = wibox.layout.stack }),
    8, 8, 4, 4), C.bg, C.ai.rule, false)

  local root = wibox.layout.fixed.vertical()
  root:add(self:_header())
  root:add(hrule(C.ai.border))
  -- the rest of the panel is the head, the rules and the input row (field, send)
  root:add(wibox.container.constraint(pad(self._chat_layout, 4, 4, 4, 4), "exact", width, height - px(84)))
  root:add(self._tag_strip)
  root:add(hrule(C.ai.rule))
  local input = wibox.layout.align.horizontal()
  input:set_expand("inside")
  input:set_middle(field)
  input:set_right(pad(send, 8, 0, 0, 0))
  root:add(pad(input, 12, 12, 8, 8))

  local g = awful.screen.focused().geometry
  self._wibox = wibox({
    x = math.floor((g.width - width) / 2),
    y = math.floor((g.height - height) / 2),
    width = width,
    height = height,
    visible = false,
    ontop = true,
    type = "dialog",
    bg = C.bg,
    fg = C.fg,
    border_width = px(2),
    border_color = C.border, -- ai-border, idle and thinking alike
  })
  self._wibox:set_widget(root)
  return self
end

return M
