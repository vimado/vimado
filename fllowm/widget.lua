local wibox = require("wibox")
local awful = require("awful")
local gears = require("gears")
local M = {}
local function colors()
  local beautiful = require("beautiful")
  if ((beautiful.bg_normal == nil) or (beautiful.bg_focus == nil)) then
    gears.debug.print_warning("fllowm: beautiful not fully initialized \226\128\148 widget colors will use Nahui fallbacks")
  else
  end
  return {bg = (beautiful.bg_normal or "#141619"), fg = (beautiful.fg_focus or "#F2EEE6"), user_fg = (beautiful.bg_focus or "#F5A524"), assistant_fg = (beautiful.fg_normal or "#B4B0A8"), error_fg = (beautiful.border_urgent or "#E26D6D"), border = (beautiful.border_focus or "#F5A524"), code_bg = (beautiful.bg_minimize or "#0E1012")}
end
local function markup(color, text)
  local escaped = tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
  return string.format("<span foreground=\"%s\">%s</span>", color, escaped)
end
local function escape_text(text)
  return tostring(text):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
end
local function make_message_widget(C, role, text)
  local label = wibox.widget.textbox()
  if (role == "prompt") then
    label:set_text("> ")
  else
  end
  label.wrap = "word"
  if (role == "user") then
    label:set_markup((markup(C.user_fg, "You: ") .. escape_text(text)))
  elseif (role == "assistant") then
    label:set_markup((markup(C.assistant_fg, "fllowm: ") .. escape_text(text)))
  elseif (role == "error") then
    label:set_markup(markup(C.error_fg, ("Error: " .. tostring(text))))
  elseif (role == "code") then
    label:set_markup(("<span font_desc=\"monospace 9\" background=\"" .. C.code_bg .. "\">" .. escape_text(text) .. "</span>"))
  else
    label:set_text(tostring(text))
  end
  return wibox.container.margin(label, 4, 4, 2, 2)
end
M.create = function(cfg)
  local C = colors()
  local instance = {}
  instance._messages = {}
  instance._scroll_offset = 0
  instance._visible = false
  instance._loading = false
  instance._confirming = false
  local chat_layout = wibox.layout.fixed.vertical()
  local chat_area = wibox.container.constraint(wibox.container.margin(chat_layout, 4, 4, 4, 4), "exact", cfg.widget.width, (cfg.widget.height - 60))
  local prompt_box = wibox.widget.textbox()
  prompt_box:set_text("> ")
  local input_area = wibox.container.margin(prompt_box, 6, 6, 4, 4)
  local sep = wibox.widget.separator()
  local title_label = wibox.widget.textbox()
  title_label:set_markup(markup(C.user_fg, "fllowm"))
  local title_bar = wibox.container.margin(title_label, 8, 8, 4, 4)
  local root_layout = wibox.layout.fixed.vertical()
  root_layout:add(title_bar)
  root_layout:add(wibox.widget.separator())
  root_layout:add(chat_area)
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
      return chat_layout:add(make_message_widget(C, "assistant", "\226\128\166"))
    else
      return nil
    end
  end
  instance.add_message = function(self, role, text)
    self._messages[(#self._messages + 1)] = {role = role, text = text}
    self._scroll_offset = 0
    return rebuild_chat()
  end
  instance.set_loading = function(self, is_loading)
    self._loading = is_loading
    return rebuild_chat()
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
  instance._start_prompt = function(self)
    if self._confirming then
      local function _6_(input)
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
      local function _10_()
        return self:hide()
      end
      local function _11_(_mod, key)
        if (key == "Escape") then
          return self:hide()
        else
          return nil
        end
      end
      return awful.prompt.run({prompt = ((self._cfg and self._cfg.widget and self._cfg.widget.prompt) or "> "), textbox = self._prompt_box, history_path = nil, exe_callback = _6_, done_callback = _10_, keypressed_callback = _11_})
    else
      local function _13_(input)
        if ((input == nil) or input:match("^%s*$")) then
          return self:_start_prompt()
        elseif (input:lower() == "/clear") then
          return self._on_clear_cb()
        else
          return self._on_input_cb(input)
        end
      end
      local function _15_()
        return self:hide()
      end
      local function _16_(_mod, key, _event)
        if (key == "Escape") then
          self:hide()
        else
        end
        if (key == "Prior") then
          instance._scroll_offset = (instance._scroll_offset + 5)
          return rebuild_chat()
        elseif (key == "Next") then
          instance._scroll_offset = math.max(0, (instance._scroll_offset - 5))
          return rebuild_chat()
        else
          return nil
        end
      end
      return awful.prompt.run({prompt = ((self._cfg and self._cfg.widget and self._cfg.widget.prompt) or "> "), textbox = self._prompt_box, history_path = (gears.filesystem.get_xdg_data_home() .. "/fllowm/prompt-history"), exe_callback = _13_, done_callback = _15_, keypressed_callback = _16_})
    end
  end
  local function _20_(_input)
    return nil
  end
  instance._on_input_cb = _20_
  local function _21_()
    return nil
  end
  instance._on_clear_cb = _21_
  return instance
end
M._colors = colors
return M
