-- spec/ai/ollama_spec.lua
require("spec.helpers.awesome_mock")

local json   = require("vimado.vendor.dkjson")
local ollama = require("vimado.ai.ollama")

describe("ollama", function()
  local cfg = {
    ollama = {
      host    = "127.0.0.1",
      port    = 11434,
      model   = "qwen2.5:3b",
      timeout = 30,
    }
  }

  describe("build_request()", function()
    it("returns curl command as a table of arguments", function()
      local cmd = ollama.build_request(cfg, {{ role = "user", content = "hi" }})
      assert.is_table(cmd)
      assert.truthy(cmd[1]:find("curl") or cmd[1] == "curl")
    end)
    it("includes the Ollama URL with host and port", function()
      local cmd = ollama.build_request(cfg, {})
      local url_found = false
      for _, v in ipairs(cmd) do
        if type(v) == "string" and v:find("11434") and v:find("api/chat") then
          url_found = true
        end
      end
      assert.is_true(url_found)
    end)
    it("includes stream=false in the JSON body", function()
      local cmd = ollama.build_request(cfg, {})
      local body = nil
      for i, v in ipairs(cmd) do
        if v == "-d" or v == "--data" then body = cmd[i+1] end
      end
      assert.is_not_nil(body)
      assert.truthy(body:find('"stream"') and body:find('false'))
    end)
    it("includes the model name in the body", function()
      local cmd = ollama.build_request(cfg, {})
      local body = nil
      for i, v in ipairs(cmd) do
        if v == "-d" or v == "--data" then body = cmd[i+1] end
      end
      assert.truthy(body:find("qwen2.5:3b"))
    end)
    it("includes messages in the body", function()
      local msgs = {{ role = "user", content = "hello world" }}
      local cmd  = ollama.build_request(cfg, msgs)
      local body = nil
      for i, v in ipairs(cmd) do
        if v == "-d" or v == "--data" then body = cmd[i+1] end
      end
      assert.truthy(body:find("hello world"))
    end)
  end)

  describe("parse_response()", function()
    it("returns parsed envelope on valid response", function()
      local raw = "{\"model\":\"qwen2.5:3b\",\"message\":{\"role\":\"assistant\",\"content\":\"{\\\"type\\\":\\\"answer\\\",\\\"text\\\":\\\"hello\\\"}\"}}"
      local envelope, err = ollama.parse_response(raw)
      assert.is_nil(err)
      assert.equals("answer", envelope.type)
      assert.equals("hello", envelope.text)
    end)
    it("returns error on empty response", function()
      local envelope, err = ollama.parse_response("")
      assert.is_nil(envelope)
      assert.is_not_nil(err)
    end)
    it("returns error on non-JSON response", function()
      local envelope, err = ollama.parse_response("connection refused")
      assert.is_nil(envelope)
      assert.is_not_nil(err)
    end)
    it("returns error when LLM content is not valid JSON", function()
      local raw = '{"message":{"role":"assistant","content":"sure, I will close it"}}'
      local envelope, err = ollama.parse_response(raw)
      assert.is_nil(envelope)
      assert.is_not_nil(err)
      assert.truthy(err:find("JSON"))
    end)
    it("returns error when Ollama wrapper has no message field", function()
      local raw = '{"error":"model not found"}'
      local envelope, err = ollama.parse_response(raw)
      assert.is_nil(envelope)
      assert.is_not_nil(err)
    end)
    it("handles action envelope", function()
      local inner = json.encode({ type = "action", name = "close_client", params = { class = "firefox" } })
      local raw = '{"message":{"role":"assistant","content":' .. json.encode(inner) .. '}}'
      local envelope, err = ollama.parse_response(raw)
      assert.is_nil(err)
      assert.equals("action", envelope.type)
      assert.equals("close_client", envelope.name)
    end)
    it("returns error on nil response", function()
      local env, err = ollama.parse_response(nil)
      assert.is_nil(env)
      assert.is_string(err)
    end)
    it("strips markdown code fences if present", function()
      local content = '```json\n{"type":"answer","text":"hi"}\n```'
      local raw = json.encode({ message = { role = "assistant", content = content } })
      local env, err = ollama.parse_response(raw)
      assert.is_nil(err)
      assert.equals("answer", env.type)
    end)
    it("returns error when envelope missing type field", function()
      local raw = json.encode({
        message = { role = "assistant", content = '{"foo":"bar"}' }
      })
      local env, err = ollama.parse_response(raw)
      assert.is_nil(env)
      assert.is_string(err)
    end)
    it("infers action type from name when type is missing", function()
      local raw = json.encode({
        message = { role = "assistant", content = '{"name":"unminimize_client","params":{}}' }
      })
      local env, err = ollama.parse_response(raw)
      assert.is_nil(err)
      assert.equals("action", env.type)
    end)
    it("infers answer type from text when type is missing", function()
      local raw = json.encode({
        message = { role = "assistant", content = '{"text":"Which window?"}' }
      })
      local env, err = ollama.parse_response(raw)
      assert.is_nil(err)
      assert.equals("answer", env.type)
    end)
  end)

  local cfg_openai = {
    ollama = {
      host    = "127.0.0.1",
      port    = 11435,
      model   = "qwen36",
      timeout = 30,
      api     = "openai",
    }
  }

  describe("build_request() openai mode", function()
    it("uses /v1/chat/completions URL", function()
      local cmd = ollama.build_request(cfg_openai, {})
      local url_found = false
      for _, v in ipairs(cmd) do
        if type(v) == "string" and v:find("11435") and v:find("v1/chat/completions") then
          url_found = true
        end
      end
      assert.is_true(url_found)
    end)
    it("still includes stream=false in body", function()
      local cmd = ollama.build_request(cfg_openai, {})
      local body = nil
      for i, v in ipairs(cmd) do
        if v == "-d" or v == "--data" then body = cmd[i+1] end
      end
      assert.truthy(body:find('"stream"') and body:find('false'))
    end)
  end)

  describe("parse_response() openai mode", function()
    it("extracts content from choices[1].message.content", function()
      local inner = require("vimado.vendor.dkjson").encode({type="answer", text="hello"})
      local raw = require("vimado.vendor.dkjson").encode({choices={{message={role="assistant", content=inner}}}})
      local envelope, err = ollama.parse_response(raw, "h", 1, "m", "openai")
      assert.is_nil(err)
      assert.equals("answer", envelope.type)
      assert.equals("hello", envelope.text)
    end)
    it("returns error when choices is missing", function()
      local raw = '{"object":"chat.completion"}'
      local envelope, err = ollama.parse_response(raw, "h", 1, "m", "openai")
      assert.is_nil(envelope)
      assert.is_not_nil(err)
    end)
    it("returns error when choices is empty", function()
      local raw = '{"choices":[]}'
      local envelope, err = ollama.parse_response(raw, "h", 1, "m", "openai")
      assert.is_nil(envelope)
      assert.is_not_nil(err)
    end)
    it("returns error when content is not valid JSON", function()
      local raw = '{"choices":[{"message":{"role":"assistant","content":"sure thing"}}]}'
      local envelope, err = ollama.parse_response(raw, "h", 1, "m", "openai")
      assert.is_nil(envelope)
      assert.is_not_nil(err)
      assert.truthy(err:find("JSON"))
    end)
    it("strips markdown fences in openai mode", function()
      local content = '```json\n{"type":"answer","text":"hi"}\n```'
      local raw = string.format('{"choices":[{"message":{"role":"assistant","content":%s}}]}',
        require("vimado.vendor.dkjson").encode(content))
      local env, err = ollama.parse_response(raw, "h", 1, "m", "openai")
      assert.is_nil(err)
      assert.equals("answer", env.type)
    end)
  end)

  describe("ping() openai mode", function()
    it("uses /v1/models URL", function()
      local url_used = nil
      -- override easy_async to capture the command
      local awful = require("awful")
      local orig = awful.spawn.easy_async
      awful.spawn.easy_async = function(cmd, _cb)
        for _, v in ipairs(cmd) do
          if type(v) == "string" and v:find("v1/models") then
            url_used = v
          end
        end
      end
      ollama.ping(cfg_openai, function() end, function() end)
      awful.spawn.easy_async = orig
      assert.is_not_nil(url_used)
      assert.truthy(url_used:find("11435"))
    end)
  end)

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
