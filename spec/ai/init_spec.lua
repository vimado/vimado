-- spec/ai/init_spec.lua
require("spec.helpers.awesome_mock")

describe("on_error notification", function()
  it("calls naughty.notify when widget is hidden", function()
    local notified = {}
    _G.naughty = { notify = function(t) notified[#notified+1] = t end }

    -- Build minimal cfg
    local cfg = require("vimado.ai.config").merge({})

    -- Create a fake chat with _visible = false
    local fake_chat = {
      _visible    = false,
      _loading    = false,
      _messages   = {},
      set_loading = function(self, v) self._loading = v end,
      add_message = function(self, role, text)
        self._messages[#self._messages+1] = { role=role, text=text }
      end,
      show = function(self) self._visible = true end,
      hide = function(self) self._visible = false end,
      toggle = function(self)
        if self._visible then self:hide() else self:show() end
      end,
      _start_prompt   = function() end,
      _on_input_cb    = function() end,
      _on_clear_cb    = function() end,
    }

    -- Capture the on_error closure by monkey-patching ollama.send
    local captured_on_error
    local ollama = require("vimado.ai.ollama")
    local orig_send = ollama.send
    ollama.send = function(c, msgs, on_response, on_error)
      captured_on_error = on_error
    end

    -- Monkey-patch widget.create to return our fake chat
    local widget = require("vimado.ai.widget")
    local orig_create = widget.create
    widget.create = function(c) return fake_chat end

    -- Also stub history and root
    _G.root = { keys = function() return {} end }

    package.loaded["vimado.ai.init"] = nil
    require("vimado.ai.init").setup({ widget = { type = "full" } })

    -- Trigger _on_input_cb so ollama.send is called and on_error is captured
    fake_chat._on_input_cb("test input")

    -- Invoke the captured callback
    assert.is_not_nil(captured_on_error)
    captured_on_error("ollama: empty response")

    -- Restore
    ollama.send = orig_send
    widget.create = orig_create

    -- naughty.notify should have been called once
    assert.equals(1, #notified)
    assert.equals("vimado AI: Ollama error", notified[1].title)
    assert.equals("ollama: empty response", notified[1].text)
  end)

  it("does NOT call naughty.notify when widget is visible", function()
    local notified = {}
    _G.naughty = { notify = function(t) notified[#notified+1] = t end }

    local cfg = require("vimado.ai.config").merge({})

    local fake_chat = {
      _visible    = true,   -- widget is open
      _loading    = false,
      _messages   = {},
      set_loading = function(self, v) self._loading = v end,
      add_message = function(self, role, text)
        self._messages[#self._messages+1] = { role=role, text=text }
      end,
      show = function(self) self._visible = true end,
      hide = function(self) self._visible = false end,
      toggle = function(self)
        if self._visible then self:hide() else self:show() end
      end,
      _start_prompt   = function() end,
      _on_input_cb    = function() end,
      _on_clear_cb    = function() end,
    }

    local captured_on_error
    local ollama = require("vimado.ai.ollama")
    local orig_send = ollama.send
    ollama.send = function(c, msgs, on_response, on_error)
      captured_on_error = on_error
    end

    local widget = require("vimado.ai.widget")
    local orig_create = widget.create
    widget.create = function(c) return fake_chat end

    _G.root = { keys = function() return {} end }

    -- Reset module cache so setup() runs fresh
    package.loaded["vimado.ai.init"] = nil
    require("vimado.ai.init").setup({ widget = { type = "full" } })

    -- Trigger _on_input_cb so ollama.send is called and on_error is captured
    fake_chat._on_input_cb("test input")

    assert.is_not_nil(captured_on_error)
    captured_on_error("ollama: empty response")

    -- Restore
    ollama.send = orig_send
    widget.create = orig_create

    assert.equals(0, #notified)
  end)
end)

describe("keybinding registration", function()
  it("defers to startup signal so root.keys(globalkeys) does not overwrite it", function()
    _G.naughty = { notify = function() end }

    -- Simulate globalkeys already registered when startup signal fires
    local current_root_keys = {"existing_global_key"}
    local root_setter_calls = {}
    _G.root = {
      keys = function(k)
        if k ~= nil then
          table.insert(root_setter_calls, k)
          current_root_keys = k
        end
        return current_root_keys
      end
    }

    local join_first_arg = nil
    local orig_join = gears.table.join
    gears.table.join = function(a, b)
      join_first_arg = a
      return {a, b}
    end

    local awful_key_mods, awful_key_key = nil, nil
    local orig_awful_key = awful.key
    awful.key = function(mods, key, fn, opts)
      awful_key_mods = mods
      awful_key_key  = key
      return {"mock_vimado AI_key"}
    end

    local fake_chat = {
      _visible = false, _messages = {},
      set_loading = function() end,
      add_message = function() end,
      toggle      = function(self) self._visible = not self._visible end,
      _start_prompt = function() end,
      _on_input_cb  = function() end,
      _on_clear_cb  = function() end,
    }

    local widget = require("vimado.ai.widget")
    local orig_create = widget.create
    widget.create = function() return fake_chat end

    awesome._reset_signals()
    package.loaded["vimado.ai.init"] = nil
    require("vimado.ai.init").setup({keybinding = {"Mod4", "F1"}, widget = {type = "full"}})

    -- Before startup: keybinding must NOT be registered yet
    assert.equals(0, #root_setter_calls,
      "root.keys setter called before startup signal — keybinding would be lost when rc.lua calls root.keys(globalkeys)")

    -- Simulate rc.lua completing: root.keys(globalkeys) is the last thing that runs
    -- The startup signal fires after that, so current_root_keys still has globalkeys
    awesome.emit_signal("startup")

    assert.equals(1, #root_setter_calls,
      "keybinding should be registered exactly once after startup signal")

    -- gears.table.join received the existing globalkeys as first arg
    assert.is_not_nil(join_first_arg)
    assert.equals("existing_global_key", join_first_arg[1],
      "existing root keys must be passed to table.join so they are preserved")

    -- awful.key built with correct binding config
    assert.is_not_nil(awful_key_mods)
    assert.equals("Mod4", awful_key_mods[1])
    assert.equals("F1", awful_key_key)

    -- Restore
    gears.table.join = orig_join
    awful.key        = orig_awful_key
    widget.create    = orig_create
  end)
end)

describe("_on_input_cb loading guard", function()
  local function make_fake_chat()
    return {
      _visible    = false,
      _loading    = false,
      _messages   = {},
      set_loading = function(self, v) self._loading = v end,
      add_message = function(self, role, text)
        self._messages[#self._messages+1] = { role=role, text=text }
      end,
      show          = function(self) self._visible = true end,
      hide          = function(self) self._visible = false end,
      toggle        = function(self)
        if self._visible then self:hide() else self:show() end
      end,
      _start_prompt = function() end,
      _on_input_cb  = function() end,
      _on_clear_cb  = function() end,
    }
  end

  local function setup_init(fake_chat)
    _G.naughty = { notify = function() end }
    _G.root    = { keys  = function() return {} end }

    local ollama = require("vimado.ai.ollama")
    local orig_send = ollama.send
    local send_calls = {}
    ollama.send = function(c, msgs, on_response, on_error)
      send_calls[#send_calls+1] = { on_response = on_response, on_error = on_error }
    end

    local widget = require("vimado.ai.widget")
    local orig_create = widget.create
    widget.create = function() return fake_chat end

    package.loaded["vimado.ai.init"] = nil
    require("vimado.ai.init").setup({ widget = { type = "full" } })

    return ollama, send_calls, orig_send, widget, orig_create
  end

  it("does NOT call ollama.send and adds one error message when _loading=true", function()
    local chat = make_fake_chat()
    local ollama, send_calls, orig_send, widget, orig_create = setup_init(chat)

    chat._loading = true
    chat._on_input_cb("hello")

    assert.equals(0, #send_calls, "ollama.send must not be called while loading")
    assert.equals(1, #chat._messages)
    assert.equals("error", chat._messages[1].role)
    assert.truthy(chat._messages[1].text:find("still thinking"),
      "error text must contain 'still thinking'")

    ollama.send   = orig_send
    widget.create = orig_create
  end)

  it("adds two error messages when called twice while _loading=true", function()
    local chat = make_fake_chat()
    local ollama, send_calls, orig_send, widget, orig_create = setup_init(chat)

    chat._loading = true
    chat._on_input_cb("first")
    chat._on_input_cb("second")

    assert.equals(0, #send_calls)
    assert.equals(2, #chat._messages,
      "each rejected input produces its own error message")

    ollama.send   = orig_send
    widget.create = orig_create
  end)

  it("calls ollama.send normally after set_loading(false)", function()
    local chat = make_fake_chat()
    local ollama, send_calls, orig_send, widget, orig_create = setup_init(chat)

    chat._loading = true
    chat._on_input_cb("blocked")   -- rejected
    chat:set_loading(false)
    chat._on_input_cb("allowed")   -- should go through

    assert.equals(1, #send_calls, "ollama.send called once after loading cleared")
    -- messages: [1]=error from blocked call, [2]=user from allowed call
    assert.equals("user", chat._messages[2].role,
      "a :user message must appear for the allowed input")

    ollama.send   = orig_send
    widget.create = orig_create
  end)
end)
