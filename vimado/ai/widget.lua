local wibox = require("wibox")
local awful = require("awful")
local gears = require("gears")
local M = {}
local function colors()
  local beautiful = require("beautiful")
  if ((beautiful.bg_normal == nil) or (beautiful.bg_focus == nil)) then
    gears.debug.print_warning("vimado AI: beautiful not fully initialized \226\128\148 widget colors will use Nahui fallbacks")
  else
  end
  return {bg = (beautiful.bg_normal or "#1A1D21"), fg = (beautiful.fg_normal or "#F2EEE6"), fg3 = (beautiful.fg_normal or "#7A7870"), user_fg = (beautiful.bg_focus or "#F5A524"), assistant_fg = (beautiful.fg_normal or "#B4B0A8"), error_fg = (beautiful.border_urgent or "#E26D6D"), border = (beautiful.border_focus or "#F5A524"), code_bg = (beautiful.bg_minimize or "#141619"), ai = (beautiful.ai or {fg = "#B488E8", hover = "#C9A4F5", ready = "#5CC2B3", soft = "rgba(180,136,232,0.12)", surface = "rgba(180,136,232,0.06)", border = "rgba(180,136,232,0.22)", thinking = "#B488E8", thinking_soft = "rgba(180,136,232,0.14)", ready_soft = "rgba(92,194,179,0.14)", tag_colors = {"#F5A524", "#5CC2B3", "#B488E8", "#D98BA8", "#B8CC6E", "#6BA7C8"}})}
end
local function set_source(cr, color)
  local rh, gh, bh = color:match("^#(%x%x)(%x%x)(%x%x)$")
  if rh then
    return cr:set_source_rgb((tonumber(rh, 16) / 255), (tonumber(gh, 16) / 255), (tonumber(bh, 16) / 255))
  else
    local rv, gv, bv, av = color:match("rgba%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,%s*([%.%d]+)%s*%)")
    if rv then
      return cr:set_source_rgba((tonumber(rv) / 255), (tonumber(gv) / 255), (tonumber(bv) / 255), tonumber(av))
    else
      return cr:set_source_rgb(0, 0, 0)
    end
  end
end
local function markup(color, text)
  local escaped = tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
  return string.format("<span foreground=\"%s\">%s</span>", color, escaped)
end
local function escape_text(text)
  return tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
end
local function make_avatar(C, role)
  local avatar = wibox.widget.base.make_widget()
  avatar.draw = function(_, _context, cr, w, h)
    local cx = (w / 2)
    local cy = (h / 2)
    if (role == "user") then
      cr:arc(cx, cy, 9, 0, (2 * math.pi))
      set_source(cr, C.user_fg)
      cr:fill()
      set_source(cr, C.code_bg)
      cr:select_font_face("sans-serif", 0, 1)
      cr:set_font_size(10)
      cr:move_to((cx - 3.5), (cy + 4))
      return cr:show_text("U")
    elseif (role == "assistant") then
      cr:arc(cx, cy, 9, 0, (2 * math.pi))
      set_source(cr, (C.ai.soft or "rgba(180,136,232,0.12)"))
      cr:fill_preserve()
      set_source(cr, (C.ai.fg or "#B488E8"))
      cr:set_line_width(1)
      cr:stroke()
      set_source(cr, (C.ai.fg or "#B488E8"))
      cr:move_to(cx, (cy - 4))
      cr:line_to((cx + 1.5), (cy - 1.5))
      cr:line_to((cx + 4), cy)
      cr:line_to((cx + 1.5), (cy + 1.5))
      cr:line_to(cx, (cy + 4))
      cr:line_to((cx - 1.5), (cy + 1.5))
      cr:line_to((cx - 4), cy)
      cr:line_to((cx - 1.5), (cy - 1.5))
      cr:close_path()
      return cr:fill()
    else
      cr:arc(cx, cy, 9, 0, (2 * math.pi))
      set_source(cr, C.error_fg)
      return cr:fill()
    end
  end
  avatar.fit = function(_, _0, _1, _2)
    return 20, 20
  end
  return avatar
end
local function make_message_widget(C, role, text)
  if (role == "code") then
    local label = wibox.widget.textbox()
    label.wrap = "word"
    label:set_markup(("<span font_desc=\"monospace 9\" background=\"" .. C.code_bg .. "\">" .. escape_text(text) .. "</span>"))
    return wibox.container.margin(label, 4, 4, 2, 2)
  else
    local row = wibox.layout.fixed.horizontal()
    local avatar = make_avatar(C, role)
    local label = wibox.widget.textbox()
    label.wrap = "word"
    if (role == "user") then
      label:set_markup(escape_text(text))
    elseif (role == "assistant") then
      label:set_markup(escape_text(text))
    elseif (role == "error") then
      label:set_markup(markup(C.error_fg, tostring(text)))
    else
      label:set_text(tostring(text))
    end
    row:add(wibox.container.margin(avatar, 4, 4, 2, 2))
    row:add(wibox.container.margin(label, 0, 4, 2, 2))
    return row
  end
end
M.create = function(cfg)
  local C = colors()
  local instance = {}
  instance._messages = {}
  instance._scroll_offset = 0
  instance._visible = false
  instance._loading = false
  instance._confirming = false
  instance._tags = {}
  local think_timer = nil
  local dot_frame = 1
  local dot_frames = {".  ", ".. ", "..."}
  local chat_layout = wibox.layout.fixed.vertical()
  local chat_area = wibox.container.constraint(wibox.container.margin(chat_layout, 4, 4, 4, 4), "exact", cfg.widget.width, (cfg.widget.height - 60))
  local prompt_box = wibox.widget.textbox()
  local input_area = wibox.container.margin(prompt_box, 6, 6, 4, 4)
  local function hrule()
    return wibox.widget({widget = wibox.widget.separator, orientation = "horizontal", forced_height = 1})
  end
  local sep = hrule()
  local status_dot = wibox.widget.base.make_widget()
  status_dot._color = (C.ai.ready or "#5CC2B3")
  status_dot.draw = function(self, _context, cr, w, h)
    cr:arc((w / 2), (h / 2), 4, 0, (2 * math.pi))
    set_source(cr, self._color)
    return cr:fill()
  end
  status_dot.fit = function(_, _0, _1, _2)
    return 8, 8
  end
  local sparkle_label = wibox.widget.textbox()
  sparkle_label:set_markup(string.format("<span foreground='%s'>\226\156\166</span>", (C.ai.fg or "#B488E8")))
  local title_label = wibox.widget.textbox()
  title_label:set_text("vimado AI")
  local hint_label = wibox.widget.textbox()
  local kb_text = (tostring((cfg.keybinding[1] or "Mod4")) .. "+" .. tostring((cfg.keybinding[2] or "g")))
  local function render_hint(state)
    return hint_label:set_markup(string.format("<span font_desc='monospace 9' foreground='%s'>%s \194\183 %s</span>", (C.fg3 or "#7A7870"), kb_text, state))
  end
  render_hint("ready")
  local close_btn = wibox.widget.textbox()
  close_btn:set_text("\195\151")
  local header_left = wibox.layout.fixed.horizontal()
  header_left:add(wibox.container.margin(status_dot, 8, 4, 3, 3))
  header_left:add(wibox.container.margin(sparkle_label, 0, 4, 0, 0))
  header_left:add(title_label)
  local header_right = wibox.layout.fixed.horizontal()
  header_right:add(wibox.container.margin(hint_label, 0, 8, 0, 0))
  header_right:add(wibox.container.margin(close_btn, 0, 8, 0, 0))
  local header_bar = wibox.layout.align.horizontal()
  header_bar:set_first(wibox.container.margin(header_left, 0, 0, 4, 4))
  header_bar:set_third(wibox.container.margin(header_right, 0, 0, 4, 4))
  local function _7_(_, _0, _1, btn)
    if (btn == 1) then
      return instance:hide()
    else
      return nil
    end
  end
  close_btn:connect_signal("button::press", _7_)
  local thinking_dots_label = wibox.widget.textbox()
  thinking_dots_label:set_text(". ")
  local thinking_text = wibox.widget.textbox()
  thinking_text:set_markup(markup((C.ai.fg or "#B488E8"), "thinking..."))
  local thinking_row
  local _9_
  do
    local row = wibox.layout.fixed.horizontal()
    row:add(thinking_dots_label)
    row:add(wibox.container.margin(thinking_text, 4, 0, 0, 0))
    _9_ = row
  end
  thinking_row = wibox.container.margin(_9_, 4, 4, 2, 2)
  local tag_strip = wibox.layout.fixed.horizontal()
  local root_layout = wibox.layout.fixed.vertical()
  root_layout:add(header_bar)
  root_layout:add(hrule())
  root_layout:add(chat_area)
  root_layout:add(tag_strip)
  root_layout:add(sep)
  root_layout:add(input_area)
  local s = awful.screen.focused()
  do
    local sw = s.geometry.width
    local sh = s.geometry.height
    local ww = cfg.widget.width
    local wh = cfg.widget.height
    local wb = wibox({x = math.floor(((sw - ww) / 2)), y = math.floor(((sh - wh) / 2)), width = ww, height = wh, ontop = true, type = "dialog", bg = C.bg, fg = C.fg, border_width = 2, border_color = C.border, visible = false})
    wb:set_widget(root_layout)
    instance._wibox = wb
    instance._chat_layout = chat_layout
    instance._prompt_box = prompt_box
    instance._cfg = cfg
  end
  local VISIBLE_LINES = 15
  local function rebuild_chat()
    chat_layout:reset()
    local msgs = instance._messages
    local start = math.max(1, ((#msgs - VISIBLE_LINES - instance._scroll_offset) + 1))
    for i = start, #msgs do
      chat_layout:add(make_message_widget(C, msgs[i].role, msgs[i].text))
    end
    if instance._loading then
      return chat_layout:add(thinking_row)
    else
      return nil
    end
  end
  instance.add_message = function(self, role, text)
    self._messages[(#self._messages + 1)] = {role = role, text = text}
    self._scroll_offset = 0
    return rebuild_chat()
  end
  instance.set_thinking = function(self, enabled)
    self._loading = enabled
    awesome.emit_signal("vimado::ai_thinking", enabled)
    if enabled then
      render_hint("thinking")
      status_dot._color = (C.ai.fg or "#B488E8")
      status_dot:emit_signal("widget::redraw_needed")
      self._wibox.border_color = (C.ai.border or C.border)
      dot_frame = 1
      thinking_dots_label:set_text(".  ")
      if think_timer then
        think_timer:stop()
        think_timer = nil
      else
      end
      if (C.ai.animate ~= false) then
        local function _12_()
          dot_frame = ((dot_frame % 3) + 1)
          return thinking_dots_label:set_text(dot_frames[dot_frame])
        end
        think_timer = gears.timer({timeout = 0.4, autostart = true, callback = _12_, call_now = false})
      else
        thinking_dots_label:set_text("...")
      end
    else
      if think_timer then
        think_timer:stop()
      else
      end
      think_timer = nil
      render_hint("ready")
      status_dot._color = (C.ai.ready or "#5CC2B3")
      status_dot:emit_signal("widget::redraw_needed")
      self._wibox.border_color = C.border
    end
    return rebuild_chat()
  end
  instance.set_loading = function(self, is_loading)
    return self:set_thinking(is_loading)
  end
  instance.set_tags = function(self, tag_list)
    self._tags = (tag_list or {})
    tag_strip:reset()
    if (tag_list and (#tag_list > 0)) then
      do
        local lbl = wibox.widget.textbox()
        lbl:set_markup(string.format("<span font_size='9000' letter_spacing='500' foreground='%s'>auto-tags</span>", (C.ai.surface or "#4B4A46")))
        tag_strip:add(wibox.container.margin(lbl, 8, 8, 2, 2))
      end
      for _, tag in ipairs(tag_list) do
        local chip = wibox.layout.fixed.horizontal()
        local d = wibox.widget.base.make_widget()
        local color = ((C.ai.tag_colors and C.ai.tag_colors[tag.color]) or "#F5A524")
        d.draw = function(_0, _context, cr, w, h)
          cr:arc((w / 2), (h / 2), 2.5, 0, (2 * math.pi))
          set_source(cr, color)
          return cr:fill()
        end
        d.fit = function(_0, _1, _2, _3)
          return 5, 5
        end
        chip:add(wibox.container.margin(d, 4, 2, 0, 0))
        do
          local txt = wibox.widget.textbox()
          txt:set_text(string.format("%d \194\183 %s", tag.n, tag.name))
          chip:add(txt)
        end
        if tag.ai_managed then
          local badge = wibox.widget.textbox()
          badge:set_markup(markup((C.ai.fg or "#B488E8"), " \226\156\166"))
          chip:add(badge)
        else
        end
        tag_strip:add(wibox.container.margin(chip, 4, 4, 2, 2))
      end
      return nil
    else
      return nil
    end
  end
  instance.clear = function(self)
    self._messages = {}
    self._scroll_offset = 0
    return rebuild_chat()
  end
  instance.show = function(self)
    self._wibox.visible = true
    self._visible = true
    return self:_start_prompt()
  end
  instance.hide = function(self)
    self._wibox.visible = false
    self._visible = false
    return nil
  end
  instance.toggle = function(self)
    if self._visible then
      return self:hide()
    else
      return self:show()
    end
  end
  instance.prompt_confirm = function(self, question, on_yes, on_no)
    self:add_message("assistant", (question .. "  [y/n]"))
    self._confirming = true
    self._confirm_cb = {yes = on_yes, no = on_no}
    return self:_start_prompt()
  end
  local function default_prompt(self)
    return ((self._cfg and self._cfg.widget and self._cfg.widget.prompt) or string.format("<span foreground='%s'>\226\156\166</span> ", (C.ai.fg or "#B488E8")))
  end
  instance._start_prompt = function(self)
    if self._confirming then
      local submitted = {false}
      local function _19_(input)
        submitted[1] = true
        local cbs = self._confirm_cb
        self._confirming = false
        self._confirm_cb = nil
        if ((input:lower() == "y") or (input:lower() == "yes")) then
          if (cbs and cbs.yes) then
            cbs.yes()
          else
          end
        else
          if (cbs and cbs.no) then
            cbs.no()
          else
          end
        end
        return self:_start_prompt()
      end
      local function _23_()
        if not submitted[1] then
          local cbs = self._confirm_cb
          self._confirming = false
          self._confirm_cb = nil
          if (cbs and cbs.no) then
            cbs.no()
          else
          end
          return self:_start_prompt()
        else
          return nil
        end
      end
      return awful.prompt.run({prompt = "[y/n] ", textbox = self._prompt_box, history_path = nil, exe_callback = _19_, done_callback = _23_})
    else
      local submitted = {false}
      local max_scroll
      local function _26_()
        return math.max(0, (#instance._messages - VISIBLE_LINES))
      end
      max_scroll = _26_
      local function _27_(input)
        submitted[1] = true
        if ((input == nil) or input:match("^%s*$")) then
          return self:_start_prompt()
        elseif (input:lower() == "/clear") then
          self._on_clear_cb()
          return self:_start_prompt()
        else
          self._on_input_cb(input)
          return self:_start_prompt()
        end
      end
      local function _29_()
        if not submitted[1] then
          return self:hide()
        else
          return nil
        end
      end
      local function _31_(_mod, key, _event)
        if (key == "Escape") then
          return self:hide()
        elseif (key == "Prior") then
          instance._scroll_offset = math.min(max_scroll(), (instance._scroll_offset + 5))
          return rebuild_chat()
        elseif (key == "Next") then
          instance._scroll_offset = math.max(0, (instance._scroll_offset - 5))
          return rebuild_chat()
        else
          return nil
        end
      end
      return awful.prompt.run({prompt = default_prompt(self), textbox = self._prompt_box, history_path = (gears.filesystem.get_xdg_data_home() .. "/vimado/ai-prompt-history"), exe_callback = _27_, done_callback = _29_, keypressed_callback = _31_})
    end
  end
  local function _34_(_input)
    return nil
  end
  instance._on_input_cb = _34_
  local function _35_()
    return nil
  end
  instance._on_clear_cb = _35_
  return instance
end
M._colors = colors
return M
