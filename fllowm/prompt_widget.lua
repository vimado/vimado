-- fllowm/prompt_widget.lua
--
-- Lightweight wibar prompt widget.
-- AI responses are delivered via naughty notifications.
-- Public API mirrors fllowm/widget.lua.

local wibox = require("wibox")
local awful = require("awful")
local gears = require("gears")

-- naughty is resolved at call-time via the global so that unit tests can
-- replace _G.naughty after reloading this module without also clearing
-- package.loaded["naughty"].
local function get_naughty()
  return naughty
end -- naughty is _G.naughty at call time

local M = {}

function M.create(cfg)
  local instance = {}
  instance._cfg = cfg

  -- ── Fields ────────────────────────────────────────────────────────────────
  instance.textbox = wibox.widget.textbox()
  instance._visible = true -- always in wibar; suppresses init.lua fallback notify
  instance._confirming = false
  instance._prompting = false
  instance._confirm_notif = nil
  instance._on_input_cb = function(input) end -- stub; replaced by init.lua
  instance._on_clear_cb = function() end -- stub; replaced by init.lua

  -- ── Public API ────────────────────────────────────────────────────────────

  function instance:add_message(role, text)
    local urgency = (role == "error") and "critical" or "normal"
    local title = (role == "code") and "fllowm [lua]" or "fllowm"
    get_naughty().notify({ title = title, text = tostring(text), urgency = urgency })
  end

  function instance:set_loading(is_loading)
    if is_loading then
      get_naughty().notify({ title = "fllowm", text = "thinking…" })
    end
    -- false: no-op — the response notification follows immediately
  end

  function instance:clear() end -- no UI state to clear

  function instance:hide() end -- prompt ends itself on Escape/Enter

  function instance:show()
    if self._confirming or self._prompting then
      return
    end
    self:_start_prompt()
  end

  function instance:toggle()
    print("foo")
    self:show()
  end

  function instance:prompt_confirm(question, on_yes, on_no)
    -- Dismiss any stale confirmation notification to prevent accumulation
    if self._confirm_notif then
      get_naughty().destroy(self._confirm_notif)
      self._confirm_notif = nil
    end
    self._confirm_notif = get_naughty().notify({
      title = "fllowm",
      text = question,
      timeout = 0,
    })
    self._confirming = true

    -- awful.prompt always calls done_callback after exe_callback on Enter.
    -- Use a closure flag so done_callback is a no-op when called post-submission.
    local submitted = false
    awful.prompt.run({
      prompt = "[y/n] ",
      textbox = self.textbox,
      history_path = nil,
      exe_callback = function(input)
        submitted = true
        local notif = self._confirm_notif
        self._confirming = false
        self._confirm_notif = nil
        if notif then
          get_naughty().destroy(notif)
        end
        if input:lower() == "y" or input:lower() == "yes" then
          if on_yes then
            on_yes()
          end
        else
          if on_no then
            on_no()
          end
        end
        self:_start_prompt()
      end,
      done_callback = function()
        if submitted then
          return
        end
        -- Escape: treat as cancellation (no)
        local notif = self._confirm_notif
        self._confirming = false
        self._confirm_notif = nil
        if notif then
          get_naughty().destroy(notif)
        end
        if on_no then
          on_no()
        end
        self:_start_prompt()
      end,
    })
  end

  -- ── Internal ─────────────────────────────────────────────────────────────

  function instance:_start_prompt()
    self._prompting = true
    -- awful.prompt always calls done_callback after exe_callback on Enter.
    -- Use a closure flag so done_callback is a no-op when called post-submission.
    local submitted = false
    awful.prompt.run({
      prompt = (self._cfg and self._cfg.widget and self._cfg.widget.prompt or "fllowm> "),
      textbox = self.textbox,
      history_path = gears.filesystem.get_xdg_data_home() .. "/fllowm/prompt-history",
      exe_callback = function(input)
        submitted = true
        self._prompting = false
        if input == nil or input:match("^%s*$") then
          self:_start_prompt()
          return
        end
        if input:lower() == "/clear" then
          self._on_clear_cb()
          self:_start_prompt()
          return
        end
        self._on_input_cb(input)
        self:_start_prompt() -- restart immediately; response arrives via notification
      end,
      done_callback = function()
        if submitted then
          return
        end
        -- Genuine Escape cancellation: clear textbox; user re-activates via keybinding
        self._prompting = false
        self.textbox:set_text("")
      end,
    })
  end

  return instance
end

return M
