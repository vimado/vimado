-- spec/ai/prompt_widget_spec.lua
require("spec.helpers.awesome_mock")
local prompt_widget = require("vimado.ai.prompt_widget")

describe("prompt_widget", function()
  -- compat requires naughty per call: forward that to the _G.naughty a test sets
  local saved_naughty
  before_each(function()
    saved_naughty = package.loaded["naughty"]
    package.loaded["naughty"] = setmetatable({}, {
      __index = function(_, k) return _G.naughty[k] end,
    })
  end)
  after_each(function() package.loaded["naughty"] = saved_naughty end)

  local function make_cfg()
    return require("vimado.ai.config").merge({})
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
      package.loaded["vimado.ai.prompt_widget"] = nil
      _G.naughty = {
        notify  = function() return {} end,
        destroy = function() end,
      }
    end)

    describe("add_message()", function()
      it("calls naughty.notify with title 'vimado AI' for assistant role", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        -- reload module so it picks up new naughty
        package.loaded["vimado.ai.prompt_widget"] = nil
        local pw = require("vimado.ai.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:add_message("assistant", "hello")

        assert.equals(1, #calls)
        assert.equals("vimado AI suggestion", calls[1].title)
        assert.equals("hello",  calls[1].text)
      end)

      it("borders assistant replies in beautiful.ai's ink, others not", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        local saved = beautiful.ai
        beautiful.ai = { fg = "#aa00aa" }
        package.loaded["vimado.ai.prompt_widget"] = nil
        local inst = require("vimado.ai.prompt_widget").create(make_cfg())

        inst:add_message("assistant", "hello")
        inst:add_message("user", "hi")
        beautiful.ai = saved

        assert.equals("#aa00aa", calls[1].border_color)
        assert.is_nil(calls[2].border_color)
      end)

      it("leaves the border alone without beautiful.ai", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        local saved = beautiful.ai
        beautiful.ai = nil
        package.loaded["vimado.ai.prompt_widget"] = nil
        local inst = require("vimado.ai.prompt_widget").create(make_cfg())

        inst:add_message("assistant", "hello")
        beautiful.ai = saved

        assert.is_nil(calls[1].border_color)
      end)

      it("uses urgency 'critical' for error role", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        package.loaded["vimado.ai.prompt_widget"] = nil
        local pw = require("vimado.ai.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:add_message("error", "boom")

        assert.equals("critical", calls[1].urgency)
      end)

      it("uses title 'vimado AI [lua]' for code role", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        package.loaded["vimado.ai.prompt_widget"] = nil
        local pw = require("vimado.ai.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:add_message("code", "x=1")

        assert.equals("vimado AI [lua]", calls[1].title)
      end)
    end)

    describe("set_loading()", function()
      it("sends 'thinking…' notification when true", function()
        local calls = {}
        _G.naughty = {
          notify  = function(t) calls[#calls+1] = t; return {} end,
          destroy = function() end,
        }
        package.loaded["vimado.ai.prompt_widget"] = nil
        local pw = require("vimado.ai.prompt_widget")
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
        package.loaded["vimado.ai.prompt_widget"] = nil
        local pw = require("vimado.ai.prompt_widget")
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
        package.loaded["vimado.ai.prompt_widget"] = nil
        local pw = require("vimado.ai.prompt_widget")
        local inst = pw.create(make_cfg())

        inst:prompt_confirm("Do it?", function() end, function() end)

        assert.equals(1, #calls)
        assert.equals("Do it?", calls[1].text)
        assert.equals(0, calls[1].timeout)
      end)

      it("does not call on_no when user submits 'y' (exe_callback then done_callback)", function()
        _G.naughty = { notify = function() return {} end, destroy = function() end }
        package.loaded["vimado.ai.prompt_widget"] = nil
        local pw = require("vimado.ai.prompt_widget")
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
      package.loaded["vimado.ai.prompt_widget"] = nil
    end)

    it("leaves _prompting true when done_callback fires after exe_callback (Enter key)", function()
      -- Collect each awful.prompt.run call separately; exe_callback restarts the
      -- prompt (calls[2]), so calls[1].done is still the original done_callback.
      local calls = {}
      awful.prompt.run = function(args)
        calls[#calls + 1] = { exe = args.exe_callback, done = args.done_callback }
      end

      local inst = require("vimado.ai.prompt_widget").create(make_cfg())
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

      local inst = require("vimado.ai.prompt_widget").create(make_cfg())
      inst:show()

      -- Simulate Escape: only done_callback fires, exe_callback never called
      captured.done()

      assert.is_false(inst._prompting,
        "_prompting must be false after Escape — prompt was genuinely cancelled")
    end)
  end)

  describe("idempotency and double-call guards", function()
    local saved_prompt_run

    before_each(function()
      saved_prompt_run = awful.prompt.run
      _G.naughty = {
        notify  = function() return {} end,
        destroy = function() end,
      }
      package.loaded["vimado.ai.prompt_widget"] = nil
    end)

    after_each(function()
      awful.prompt.run = saved_prompt_run
      package.loaded["vimado.ai.prompt_widget"] = nil
    end)

    it("show() while already prompting does not call awful.prompt.run a second time", function()
      local call_count = 0
      awful.prompt.run = function() call_count = call_count + 1 end

      local inst = require("vimado.ai.prompt_widget").create(
        make_cfg())

      inst:show()   -- _prompting becomes true, call_count = 1
      inst:show()   -- guard: _prompting=true, must not call again

      assert.equals(1, call_count,
        "awful.prompt.run must not be called a second time while prompting")
    end)

    it("show() while confirming does not call awful.prompt.run", function()
      local call_count = 0
      awful.prompt.run = function() call_count = call_count + 1 end

      local inst = require("vimado.ai.prompt_widget").create(
        make_cfg())

      -- Put widget into confirming state directly
      inst._confirming = true
      inst:show()

      assert.equals(0, call_count,
        "awful.prompt.run must not be called when confirming")
    end)

    it("prompt_confirm called twice: old notif destroyed, new callbacks active, _confirming=true", function()
      local destroyed = {}
      local notif_counter = 0
      _G.naughty = {
        notify  = function() notif_counter = notif_counter + 1; return notif_counter end,
        destroy = function(n) destroyed[#destroyed+1] = n end,
      }
      -- reload after custom naughty so the module picks up the new mock
      package.loaded["vimado.ai.prompt_widget"] = nil

      local prompt_calls = {}
      awful.prompt.run = function(args)
        prompt_calls[#prompt_calls+1] = { exe = args.exe_callback, done = args.done_callback }
      end

      local inst = require("vimado.ai.prompt_widget").create(
        make_cfg())

      local yes1, yes2 = 0, 0
      inst:prompt_confirm("First?",  function() yes1 = yes1 + 1 end, function() end)
      inst:prompt_confirm("Second?", function() yes2 = yes2 + 1 end, function() end)

      -- First notif (value=1) must have been destroyed when second prompt_confirm ran
      local first_notif_destroyed = false
      for _, v in ipairs(destroyed) do if v == 1 then first_notif_destroyed = true end end
      assert.is_true(first_notif_destroyed,
        "first notification must be destroyed when prompt_confirm is called a second time")

      assert.is_true(inst._confirming, "_confirming must be true after second call")

      -- The active callbacks belong to the second call
      prompt_calls[#prompt_calls].exe("y")
      assert.equals(1, yes2, "second on_yes must fire")
      assert.equals(0, yes1, "first on_yes must NOT fire")
    end)

    it("confirm done_callback without exe_callback (Escape) calls on_no and sets _confirming=false", function()
      local captured = {}
      awful.prompt.run = function(args)
        captured.exe  = args.exe_callback
        captured.done = args.done_callback
      end

      local inst = require("vimado.ai.prompt_widget").create(
        make_cfg())

      local no_count = 0
      inst:prompt_confirm("Do it?", function() end, function() no_count = no_count + 1 end)

      -- Simulate Escape: done fires, exe never called
      captured.done()

      assert.equals(1, no_count, "on_no must fire on Escape")
      assert.is_false(inst._confirming, "_confirming must be false after Escape")
    end)

    it("set_loading(true) called twice sends two notifications (no dedup)", function()
      local calls = {}
      _G.naughty = {
        notify  = function(t) calls[#calls+1] = t; return {} end,
        destroy = function() end,
      }
      -- reload after custom naughty so the module picks up the new mock
      package.loaded["vimado.ai.prompt_widget"] = nil

      local inst = require("vimado.ai.prompt_widget").create(
        make_cfg())

      inst:set_loading(true)
      inst:set_loading(true)

      assert.equals(2, #calls,
        "each set_loading(true) call produces its own notification")
    end)

    it("show() while not prompting and not confirming calls awful.prompt.run exactly once", function()
      local call_count = 0
      awful.prompt.run = function() call_count = call_count + 1 end

      local inst = require("vimado.ai.prompt_widget").create(
        make_cfg())

      assert.is_false(inst._prompting)
      assert.is_false(inst._confirming)

      inst:show()

      assert.is_true(inst._prompting,
        "show() must set _prompting=true so the prompt is active")
      assert.equals(1, call_count,
        "awful.prompt.run must be called exactly once on a fresh show()")
    end)
  end)

  describe("on somewm (#434)", function()
    local compat = require("vimado.compat")
    local saved_loaded, saved_global, saved_prompt_run
    local sent, destroyed, prompts

    before_each(function()
      saved_loaded, saved_global = package.loaded["naughty"], _G.naughty
      saved_prompt_run = awful.prompt.run
      sent, destroyed, prompts = {}, 0, {}
      -- somewm: no naughty.notify, no naughty.destroy
      _G.naughty = {
        notification = function(t)
          sent[#sent+1] = t
          return { destroy = function() destroyed = destroyed + 1 end }
        end,
      }
      package.loaded["naughty"] = _G.naughty
      awful.prompt.run = function(args) prompts[#prompts+1] = args end
      compat.somewm = true
      package.loaded["vimado.ai.prompt_widget"] = nil
    end)

    after_each(function()
      compat.somewm = false
      package.loaded["naughty"], _G.naughty = saved_loaded, saved_global
      awful.prompt.run = saved_prompt_run
      package.loaded["vimado.ai.prompt_widget"] = nil
    end)

    local function create()
      return require("vimado.ai.prompt_widget").create(make_cfg())
    end

    it("toasts messages and loading through naughty.notification", function()
      local inst = create()
      inst:add_message("assistant", "hello")
      inst:set_loading(true)
      assert.equals(2, #sent)
    end)

    it("destroys the question on submit, Escape and a second question", function()
      local inst = create()
      inst:prompt_confirm("First?")
      inst:prompt_confirm("Second?")
      assert.equals(1, destroyed)
      prompts[#prompts].exe_callback("y")
      assert.equals(2, destroyed)
      inst._prompting = false
      inst:prompt_confirm("Third?")
      prompts[#prompts].done_callback()
      assert.equals(3, destroyed)
    end)
  end)
end)
