-- spec/ai/ollama_spec.lua
require("spec.helpers.awesome_mock")

local ollama = require("vimado.ai.ollama")

describe("ollama", function()
  local cfg_openai = {
    ollama = {
      host    = "127.0.0.1",
      port    = 11435,
      model   = "qwen36",
      timeout = 30,
      api     = "openai",
    }
  }

  describe("list_models() openai mode", function()
    it("uses /v1/models URL", function()
      local url_used = nil
      local awful = require("awful")
      local orig = awful.spawn.easy_async
      awful.spawn.easy_async = function(cmd, _cb)
        for _, v in ipairs(cmd) do
          if type(v) == "string" and v:find("v1/models") then
            url_used = v
          end
        end
      end
      ollama.list_models(cfg_openai, function() end, function() end)
      awful.spawn.easy_async = orig
      assert.is_not_nil(url_used)
    end)
    it("extracts model names from data[].id", function()
      local awful = require("awful")
      local orig = awful.spawn.easy_async
      local captured_cb = nil
      awful.spawn.easy_async = function(_cmd, cb) captured_cb = cb end
      local result = nil
      ollama.list_models(cfg_openai, function(s) result = s end, function() end)
      awful.spawn.easy_async = orig
      local response = '{"object":"list","data":[{"id":"qwen36"},{"id":"llama3"}]}'
      captured_cb(response, "", nil, 0)
      assert.is_not_nil(result)
      assert.truthy(result:find("qwen36"))
      assert.truthy(result:find("llama3"))
    end)
  end)
end)
