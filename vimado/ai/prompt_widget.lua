-- vimado/ai/prompt_widget.lua — the "simple" chat: an awful.prompt in a textbox
-- the user's rc.lua places, replies as toasts (docs/ai.md). Runtime.
local wibox = require("wibox")
local T = require("vimado.skin").t
local compat = require("vimado.compat")
local toast = require("vimado.ai.toast")
local prompt = require("vimado.ai.prompt")

local M = {}

-- theme.lua's theme.ai, as the bar pill reads it; nil before beautiful.init
local function theme_ai() return require("beautiful").ai end

local TITLES = { code = "vimado AI [lua]", assistant = "vimado AI suggestion" }

local Prompt = {}
Prompt.__index = Prompt

function Prompt:add_message(role, text)
  local ai = theme_ai()
  toast.notify({
    title = TITLES[role] or "vimado AI",
    text = tostring(text),
    urgency = role == "error" and "critical" or "normal",
    border_color = role == "assistant" and ai and ai.fg or nil,
  })
end

function Prompt:set_loading(loading)
  self._loading = loading
  if loading then toast.notify({ title = "vimado AI", text = T("ai_thinking") }) end
end

-- nothing to clear or hide: the replies were toasts, the textbox is the user's
function Prompt:clear() end
function Prompt:hide() end

function Prompt:show()
  if not (self._confirming or self._prompting) then self:_start_prompt() end
end

function Prompt:toggle() self:show() end

function Prompt:_drop_question()
  local n = self._confirm_notif
  self._confirm_notif = nil
  if n then compat.destroy(n) end
end

function Prompt:prompt_confirm(question, on_yes, on_no)
  self:_drop_question()
  self._confirm_notif = toast.notify({ title = "vimado AI", text = question, timeout = 0 })
  self._confirming = true
  prompt.confirm(self, self.textbox, function(yes)
    self._confirming = false
    self:_drop_question()
    local cb = on_no
    if yes then cb = on_yes end
    if cb then cb() end
  end)
end

function Prompt:_start_prompt()
  self._prompting = true
  local ai = theme_ai()
  prompt.ask(self, {
    prompt = self._cfg.widget.prompt
      or ai and ("<span foreground='%s'>✦</span> "):format(require("vimado.ai.inks")(ai).fg)
      or "> ",
    textbox = self.textbox,
    on_submit = function() self._prompting = false end,
    on_escape = function()
      self._prompting = false
      self.textbox:set_text("")
    end,
  })
end

function M.create(cfg)
  return setmetatable({
    textbox = wibox.widget.textbox(),
    _cfg = cfg,
    _visible = true,
    _loading = false,
    _confirming = false,
    _prompting = false,
    -- vimado.ai.setup puts its own in
    _on_input_cb = function() end,
    _on_clear_cb = function() end,
  }, Prompt)
end

return M
