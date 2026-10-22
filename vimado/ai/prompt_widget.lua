local wibox = require("wibox")
local awful = require("awful")
local gears = require("gears")
local naughty = require("naughty")
local function get_naughty()
  return (_G.naughty or require("naughty"))
end
local M = {}
M.create = function(cfg)
  local instance = {}
  instance._cfg = cfg
  instance.textbox = wibox.widget.textbox()
  instance._visible = true
  instance._loading = false
  instance._confirming = false
  instance._prompting = false
  instance._confirm_notif = nil
  local function _1_(_input)
    return nil
  end
  instance._on_input_cb = _1_
  local function _2_()
    return nil
  end
  instance._on_clear_cb = _2_
  instance.add_message = function(self, role, text)
    local urgency
    if (role == "error") then
      urgency = "critical"
    else
      urgency = "normal"
    end
    local title
    if (role == "code") then
      title = "vimado AI [lua]"
    elseif (role == "assistant") then
      title = "vimado AI suggestion"
    else
      title = "vimado AI"
    end
    local ai_fg = (self._cfg and self._cfg.theme_ai and self._cfg.theme_ai.fg)
    local use_ai = ((role == "assistant") and ai_fg)
    if use_ai then
      return get_naughty().notify({title = title, text = tostring(text), urgency = urgency, border_color = ai_fg})
    else
      return get_naughty().notify({title = title, text = tostring(text), urgency = urgency})
    end
  end
  instance.set_loading = function(self, is_loading)
    self._loading = is_loading
    if is_loading then
      return get_naughty().notify({title = "vimado AI", text = "thinking\226\128\166"})
    else
      return nil
    end
  end
  instance.clear = function(_self)
    return nil
  end
  instance.hide = function(_self)
    return nil
  end
  instance.show = function(self)
    if not (self._confirming or self._prompting) then
      return self:_start_prompt()
    else
      return nil
    end
  end
  instance.toggle = function(self)
    return self:show()
  end
  instance.prompt_confirm = function(self, question, on_yes, on_no)
    if self._confirm_notif then
      get_naughty().destroy(self._confirm_notif)
      self._confirm_notif = nil
    else
    end
    self._confirm_notif = get_naughty().notify({title = "vimado AI", text = question, timeout = 0})
    self._confirming = true
    local submitted = false
    local function _9_(input)
      submitted = true
      local notif = self._confirm_notif
      self._confirming = false
      self._confirm_notif = nil
      if notif then
        get_naughty().destroy(notif)
      else
      end
      if ((input:lower() == "y") or (input:lower() == "yes")) then
        if on_yes then
          on_yes()
        else
        end
      else
        if on_no then
          on_no()
        else
        end
      end
      return self:_start_prompt()
    end
    local function _14_()
      if not submitted then
        local notif = self._confirm_notif
        self._confirming = false
        self._confirm_notif = nil
        if notif then
          get_naughty().destroy(notif)
        else
        end
        if on_no then
          on_no()
        else
        end
        return self:_start_prompt()
      else
        return nil
      end
    end
    return awful.prompt.run({prompt = "[y/n] ", textbox = self.textbox, history_path = nil, exe_callback = _9_, done_callback = _14_})
  end
  instance._start_prompt = function(self)
    self._prompting = true
    local submitted = false
    local or_18_ = (self._cfg and self._cfg.widget and self._cfg.widget.prompt)
    if not or_18_ then
      if (self._cfg and self._cfg.theme_ai) then
        or_18_ = string.format("<span foreground='%s'>\226\156\166</span> ", (self._cfg.theme_ai.fg or "#B488E8"))
      else
        or_18_ = "> "
      end
    end
    local function _20_(input)
      submitted = true
      self._prompting = false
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
    local function _22_()
      if not submitted then
        self._prompting = false
        return self.textbox:set_text("")
      else
        return nil
      end
    end
    return awful.prompt.run({prompt = or_18_, textbox = self.textbox, history_path = (gears.filesystem.get_xdg_data_home() .. "/vimado/ai-prompt-history"), exe_callback = _20_, done_callback = _22_})
  end
  return instance
end
return M
