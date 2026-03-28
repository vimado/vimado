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
    end)
  end)
end)
