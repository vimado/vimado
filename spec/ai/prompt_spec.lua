-- spec/ai/prompt_spec.lua
require("spec.helpers.awesome_mock")
local awful = require("awful")
local prompt = require("vimado.ai.prompt")

describe("prompt", function()
  local orig, ran, log, chat
  before_each(function()
    orig, log = awful.prompt.run, {}
    awful.prompt.run = function(args) ran = args end
    chat = {
      _on_input_cb = function(text) log[#log + 1] = "input " .. text end,
      _on_clear_cb = function() log[#log + 1] = "clear" end,
      _start_prompt = function() log[#log + 1] = "again" end,
    }
  end)
  after_each(function() awful.prompt.run = orig end)

  -- as awful.prompt: Enter runs exe_callback then done_callback, Escape only the latter
  local function enter(text)
    ran.exe_callback(text)
    ran.done_callback()
  end
  local function escape() ran.done_callback() end

  describe("ask()", function()
    before_each(function()
      prompt.ask(chat, {
        prompt = "> ",
        on_submit = function() log[#log + 1] = "submit" end,
        on_escape = function() log[#log + 1] = "escape" end,
      })
    end)

    it("sends a line, then prompts again", function()
      enter("hello")
      assert.same({ "submit", "input hello", "again" }, log)
    end)

    it("sends nothing for a blank line", function()
      enter("  \t")
      assert.same({ "submit", "again" }, log)
    end)

    it("clears on /clear, whatever its case", function()
      enter("/Clear")
      assert.same({ "submit", "clear", "again" }, log)
    end)

    it("ends the loop on Escape", function()
      escape()
      assert.same({ "escape" }, log)
    end)
  end)

  describe("confirm()", function()
    before_each(function()
      prompt.confirm(chat, {}, function(yes) log[#log + 1] = tostring(yes) end)
    end)

    for _, word in ipairs({ "y", "Y", "yes", "YES" }) do
      it("reads " .. word .. " as a yes, once", function()
        enter(word)
        assert.same({ "true", "again" }, log)
      end)
    end

    for _, word in ipairs({ "n", "", "yep" }) do
      it("reads '" .. word .. "' as a no", function()
        enter(word)
        assert.same({ "false", "again" }, log)
      end)
    end

    it("reads Escape as a no", function()
      escape()
      assert.same({ "false", "again" }, log)
    end)
  end)
end)
