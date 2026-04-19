local json = require("dkjson")
local M = {}
M.build_request = function(cfg, messages)
  local url = string.format("http://%s:%d/api/chat", cfg.ollama.host, cfg.ollama.port)
  local body = json.encode({model = cfg.ollama.model, messages = messages, stream = false})
  return {"curl", "--silent", "--max-time", tostring(cfg.ollama.timeout), "-H", "Content-Type: application/json", "-d", body, url}
end
M.parse_response = function(raw)
  if (not raw or (raw == "")) then
    return nil, "ollama: empty response"
  else
    local wrapper, _, err = json.decode(raw)
    if (err or (type(wrapper) ~= "table")) then
      return nil, ("ollama: malformed JSON response: " .. tostring(err))
    else
      if (not wrapper.message or (type(wrapper.message.content) ~= "string")) then
        return nil, ("ollama: API error: " .. tostring((wrapper.error or "missing message.content")))
      else
        local raw_content = wrapper.message.content
        local stripped = (raw_content:match("^%s*```[^\n]*\n(.-)```%s*$") or raw_content)
        local content = stripped:match("^%s*(.-)%s*$")
        local envelope, _0, inner_err = json.decode(content)
        if (inner_err or (type(envelope) ~= "table")) then
          return nil, ("ollama: LLM response content is not valid JSON: " .. content:sub(1, 200))
        else
          if not envelope.type then
            return nil, "ollama: envelope missing 'type' field"
          else
            return envelope, nil
          end
        end
      end
    end
  end
end
M.send = function(cfg, messages, on_response, on_error)
  local awful = require("awful")
  local cmd = M.build_request(cfg, messages)
  local function _6_(stdout, stderr, _, code)
    if (code ~= 0) then
      return on_error(string.format("ollama: curl failed (exit %d): %s", code, (stderr or "")))
    else
      local envelope, err = M.parse_response(stdout)
      if err then
        return on_error(err)
      else
        return on_response(envelope)
      end
    end
  end
  return awful.spawn.easy_async(cmd, _6_)
end
return M
