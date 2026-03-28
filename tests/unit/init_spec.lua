-- tests/unit/init_spec.lua
require("tests.helpers.awesome_mock")

describe("on_error notification", function()
  it("calls naughty.notify when widget is hidden", function()
    local notified = {}
    _G.naughty = { notify = function(t) notified[#notified+1] = t end }

    -- Build minimal cfg
    local cfg = require("fllowm.config").merge({})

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
    local ollama = require("fllowm.ollama")
    local orig_send = ollama.send
    ollama.send = function(c, msgs, on_response, on_error)
      captured_on_error = on_error
    end

    -- Monkey-patch widget.create to return our fake chat
    local widget = require("fllowm.widget")
    local orig_create = widget.create
    widget.create = function(c) return fake_chat end

    -- Also stub history and root
    _G.root = { keys = function() return {} end }

    package.loaded["fllowm.init"] = nil
    require("fllowm.init").setup({ widget = { type = "full" } })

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
    assert.equals("fllowm: Ollama error", notified[1].title)
    assert.equals("ollama: empty response", notified[1].text)
  end)

  it("does NOT call naughty.notify when widget is visible", function()
    local notified = {}
    _G.naughty = { notify = function(t) notified[#notified+1] = t end }

    local cfg = require("fllowm.config").merge({})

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
    local ollama = require("fllowm.ollama")
    local orig_send = ollama.send
    ollama.send = function(c, msgs, on_response, on_error)
      captured_on_error = on_error
    end

    local widget = require("fllowm.widget")
    local orig_create = widget.create
    widget.create = function(c) return fake_chat end

    _G.root = { keys = function() return {} end }

    -- Reset module cache so setup() runs fresh
    package.loaded["fllowm.init"] = nil
    require("fllowm.init").setup({ widget = { type = "full" } })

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
