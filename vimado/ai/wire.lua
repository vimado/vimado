-- vimado/ai/wire.lua — the Ollama / OpenAI-compatible wire format: curl argv out,
-- JSON replies in. vimado/ai/ollama.lua runs it. Pure.
local json = require("vimado.vendor.dkjson")
local defaults = require("vimado.ai.config").defaults

local M = {}

local ENDPOINTS = {
  ollama = { chat = "/api/chat", models = "/api/tags" },
  openai = { chat = "/v1/chat/completions", models = "/v1/models" },
}

local function url(ollama, what)
  local paths = ollama.api == "openai" and ENDPOINTS.openai or ENDPOINTS.ollama
  return ("http://%s:%d%s"):format(ollama.host, ollama.port, paths[what])
end

-- argv sending `messages` ({ role, content } list) to the chat endpoint
function M.build_request(cfg, messages)
  local o = cfg.ollama
  local body = json.encode({
    model = o.model,
    stream = false,
    max_tokens = o.max_tokens or defaults.ollama.max_tokens,
    messages = messages,
  })
  return { "curl", "--silent", "--max-time", tostring(o.timeout),
    "-H", "Content-Type: application/json", "-d", body, url(o, "chat") }
end

-- argv listing the server's models
function M.models_request(cfg)
  return { "curl", "--silent", "--max-time", tostring(cfg.ollama.timeout), url(cfg.ollama, "models") }
end

-- the model list as text, one "  - name" a line | nil, error
function M.models_text(raw, cfg)
  local o = cfg.ollama
  local reply, _, err = json.decode(raw)
  if err or type(reply) ~= "table" then
    return nil, ("Ollama [host:%s:%s] malformed response: %s"):format(o.host, o.port, tostring(err))
  end
  local list, field = reply.models, "name"
  if o.api == "openai" then list, field = reply.data, "id" end
  if not list then return "No models available" end
  local names = {}
  for i, m in ipairs(list) do names[i] = "  - " .. tostring(m[field]) end
  return table.concat(names, "\n")
end

-- every error names the server and the model it came from
function M.error_prefix(host, port, model)
  return ("ollama [host:%s:%s model:%s] "):format(tostring(host), tostring(port), tostring(model))
end

local function strip_fences(text)
  text = text:gsub("^%s*```[^\n]*\n?", "")
  text = text:gsub("```%s*$", "")
  return text:match("^%s*(.-)%s*$")
end

-- models sometimes drop `type` when the shape is unambiguous
local function infer_type(envelope)
  if type(envelope.name) == "string" then return "action" end
  if type(envelope.code) == "string" then return "lua" end
  -- answer and question dispatch identically
  if type(envelope.text) == "string" then return "answer" end
  return nil
end

-- the model's reply envelope ({ type = "action" | "lua" | "answer" | "question", ... })
-- out of the server's response | nil, error
function M.parse_response(raw, host, port, model, api)
  local function fail(msg) return nil, M.error_prefix(host, port, model) .. msg end
  if not raw or raw == "" then return fail("empty response") end
  local reply, _, err = json.decode(raw)
  if err or type(reply) ~= "table" then
    return fail("malformed JSON response: " .. tostring(err))
  end

  local choice = reply.choices and reply.choices[1]
  local message, api_err = reply.message, reply.error
  if api == "openai" then
    message = choice and choice.message
    if type(api_err) == "table" then api_err = api_err.message or api_err end
  end
  local content = message and message.content
  if type(content) ~= "string" then
    return fail("API error: " .. tostring(api_err or "missing content"))
  end

  local text = strip_fences(content)
  local envelope, _, inner_err = json.decode(text)
  if inner_err or type(envelope) ~= "table" then
    -- "length" here usually means reasoning ate max_tokens
    local reason = choice and choice.finish_reason
    return fail("LLM response content is not valid JSON"
      .. (reason and " (finish_reason=" .. tostring(reason) .. ")" or "")
      .. ": " .. text:sub(1, 200))
  end
  envelope.type = envelope.type or infer_type(envelope)
  if not envelope.type then
    return fail("envelope missing 'type' field: " .. text:sub(1, 200))
  end
  return envelope
end

return M
