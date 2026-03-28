-- tests/unit/prompt_widget_spec.lua
require("tests.helpers.awesome_mock")
local prompt_widget = require("fllowm.prompt_widget")

describe("prompt_widget", function()
  local function make_cfg()
    return require("fllowm.config").merge({})
  end

  describe("create()", function()
    it("returns instance with a textbox widget", function()
      local inst = prompt_widget.create(make_cfg())
      assert.is_not_nil(inst.textbox)
      assert.is_not_nil(inst.textbox.set_text)
    end)

    it("sets _visible = true", function()
      local inst = prompt_widget.create(make_cfg())
      assert.is_true(inst._visible)
    end)

    it("provides callable _on_input_cb stub", function()
      local inst = prompt_widget.create(make_cfg())
      assert.is_function(inst._on_input_cb)
      -- must not error when called
      inst._on_input_cb("test")
    end)

    it("provides callable _on_clear_cb stub", function()
      local inst = prompt_widget.create(make_cfg())
      assert.is_function(inst._on_clear_cb)
      inst._on_clear_cb()
    end)
  end)

  describe("with naughty override", function()
    after_each(function()
      package.loaded["fllowm.prompt_widget"] = nil
      _G.naughty = {
        notify  = function() return {} end,
        destroy = function() end,
      }
    end)

    describe("add_message()", function()
      it("calls naughty.notify with title 'fllowm' for assistant role", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        -- reload module so it picks up new naughty
        package.loaded["fllowm.prompt_widget"] = nil
        local pw = require("fllowm.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:add_message("assistant", "hello")

        assert.equals(1, #calls)
        assert.equals("fllowm", calls[1].title)
        assert.equals("hello",  calls[1].text)
      end)

      it("uses urgency 'critical' for error role", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        package.loaded["fllowm.prompt_widget"] = nil
        local pw = require("fllowm.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:add_message("error", "boom")

        assert.equals("critical", calls[1].urgency)
      end)

      it("uses title 'fllowm [lua]' for code role", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        package.loaded["fllowm.prompt_widget"] = nil
        local pw = require("fllowm.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:add_message("code", "x=1")

        assert.equals("fllowm [lua]", calls[1].title)
      end)
    end)

    describe("set_loading()", function()
      it("sends 'thinking…' notification when true", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        package.loaded["fllowm.prompt_widget"] = nil
        local pw = require("fllowm.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:set_loading(true)

        assert.equals(1, #calls)
        assert.truthy(calls[1].text:find("thinking"))
      end)

      it("does not call naughty.notify when false", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        package.loaded["fllowm.prompt_widget"] = nil
        local pw = require("fllowm.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:set_loading(false)

        assert.equals(0, #calls)
      end)
    end)

    describe("prompt_confirm()", function()
      it("sends a notification with the question text and timeout=0", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        package.loaded["fllowm.prompt_widget"] = nil
        local pw = require("fllowm.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:prompt_confirm("Do it?", function() end, function() end)

        assert.equals(1, #calls)
        assert.equals("Do it?", calls[1].text)
        assert.equals(0, calls[1].timeout)
      end)

      it("does not call on_no when user submits 'y' (exe_callback then done_callback)", function()
        _G.naughty = { notify = function() return {} end, destroy = function() end }
        package.loaded["fllowm.prompt_widget"] = nil
        local pw = require("fllowm.prompt_widget")
        local inst = pw.create(make_cfg())

        -- Collect each awful.prompt.run invocation separately so the second
        -- call (from _start_prompt inside exe_callback) does not overwrite the
        -- first call's (prompt_confirm's) done_callback.
        local calls = {}
        awful.prompt.run = function(args)
          calls[#calls + 1] = { exe = args.exe_callback, done = args.done_callback }
        end

        local yes_count, no_count = 0, 0
        inst:prompt_confirm("Do it?",
          function() yes_count = yes_count + 1 end,
          function() no_count  = no_count  + 1 end)

        -- calls[1] is from prompt_confirm; its exe fires then awful.prompt
        -- calls done on the same invocation.
        calls[1].exe("y")   -- submits "y" → on_yes, then _start_prompt (calls[2])
        calls[1].done()     -- awful.prompt always fires done after exe on Enter

        assert.equals(1, yes_count, "on_yes should fire exactly once")
        assert.equals(0, no_count,  "on_no must not fire when user confirmed")
      end)
    end)
  end)

  describe("_start_prompt() / show() callback sequencing", function()
    local saved_prompt_run

    before_each(function()
      saved_prompt_run = awful.prompt.run
    end)

    after_each(function()
      awful.prompt.run = saved_prompt_run
      package.loaded["fllowm.prompt_widget"] = nil
    end)

    it("leaves _prompting true when done_callback fires after exe_callback (Enter key)", function()
      -- Collect each awful.prompt.run call separately; exe_callback restarts the
      -- prompt (calls[2]), so calls[1].done is still the original done_callback.
      local calls = {}
      awful.prompt.run = function(args)
        calls[#calls + 1] = { exe = args.exe_callback, done = args.done_callback }
      end

      local inst = require("fllowm.prompt_widget").create(make_cfg())
      inst._on_input_cb = function() end  -- prevent Ollama side-effects
      inst:show()   -- installs calls[1]

      -- Simulate awful.prompt on Enter: exe fires (installs calls[2]), then
      -- awful.prompt calls done on the same (first) invocation.
      calls[1].exe("hello")
      calls[1].done()

      assert.is_true(inst._prompting,
        "_prompting must stay true after Enter — done_callback must not override restart")
    end)

    it("sets _prompting false when done_callback fires alone (Escape key)", function()
      local captured = {}
      awful.prompt.run = function(args)
        captured.exe  = args.exe_callback
        captured.done = args.done_callback
      end

      local inst = require("fllowm.prompt_widget").create(make_cfg())
      inst:show()

      -- Simulate Escape: only done_callback fires, exe_callback never called
      captured.done()

      assert.is_false(inst._prompting,
        "_prompting must be false after Escape — prompt was genuinely cancelled")
    end)
  end)
end)
