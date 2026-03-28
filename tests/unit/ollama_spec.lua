-- tests/unit/ollama_spec.lua
require("tests.helpers.awesome_mock")

local json   = require("dkjson")
local ollama = require("fllowm.ollama")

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
        message = { role = "assistant", content = '{"name":"foo"}' }
      })
      local env, err = ollama.parse_response(raw)
      assert.is_nil(env)
      assert.is_string(err)
    end)
  end)
end)
