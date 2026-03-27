-- fllowm/ollama.lua
local json = require("dkjson")

local M = {}

-- Build the curl argv table for an Ollama /api/chat request.
-- Returns a table suitable for awful.spawn.easy_async.
function M.build_request(cfg, messages)
  local url  = string.format("http://%s:%d/api/chat", cfg.ollama.host, cfg.ollama.port)
  local body = json.encode({
    model    = cfg.ollama.model,
    stream   = false,
    messages = messages,
  })
  return {
    "curl",
    "--silent",
    "--max-time", tostring(cfg.ollama.timeout),
    "-H", "Content-Type: application/json",
    "-d", body,
    url,
  }
end

-- Parse the raw stdout string from Ollama into a typed envelope table.
-- Returns: envelope_table, nil  on success
--          nil, error_string    on failure
function M.parse_response(raw)
  if not raw or raw == "" then
    return nil, "ollama: empty response"
  end

  -- Parse outer Ollama wrapper
  local wrapper, _, err = json.decode(raw)
  if err or type(wrapper) ~= "table" then
    return nil, "ollama: malformed JSON response: " .. tostring(err)
  end

  if not wrapper.message or type(wrapper.message.content) ~= "string" then
    local api_err = wrapper.error or "missing message.content"
    return nil, "ollama: API error: " .. tostring(api_err)
  end

  -- Parse inner LLM envelope (the content field should be a JSON string)
  local content = wrapper.message.content
  -- Strip optional code fence or leading/trailing whitespace
  content = content:match("^%s*```[^\n]*\n(.-)```%s*$") or content
  content = content:match("^%s*(.-)%s*$")

  local envelope, _, inner_err = json.decode(content)
  if inner_err or type(envelope) ~= "table" then
    return nil, "ollama: LLM response content is not valid JSON: " .. content:sub(1, 200)
  end

  if not envelope.type then
    return nil, "ollama: envelope missing 'type' field"
  end

  return envelope, nil
end

-- Send a request to Ollama asynchronously.
-- on_response(envelope)     called on success with parsed envelope
-- on_error(error_string)    called on any failure
function M.send(cfg, messages, on_response, on_error)
  local awful = require("awful")
  local cmd   = M.build_request(cfg, messages)

  awful.spawn.easy_async(cmd, function(stdout, stderr, reason, code)
    if code ~= 0 then
      on_error(string.format("ollama: curl failed (exit %d): %s", code, stderr or ""))
      return
    end
    local envelope, err = M.parse_response(stdout)
    if err then
      on_error(err)
    else
      on_response(envelope)
    end
  end)
end

return M
