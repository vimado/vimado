local json = require("vimado.vendor.dkjson")
local M = {}
M.build_request = function(cfg, messages)
  local api = (cfg.ollama.api or "ollama")
  local endpoint
  if (api == "openai") then
    endpoint = "/v1/chat/completions"
  else
    endpoint = "/api/chat"
  end
  local url = string.format("http://%s:%d%s", cfg.ollama.host, cfg.ollama.port, endpoint)
  local max_tokens = (cfg.ollama.max_tokens or 1024)
  local body = json.encode({model = cfg.ollama.model, max_tokens = max_tokens, messages = messages, stream = false})
  return {"curl", "--silent", "--max-time", tostring(cfg.ollama.timeout), "-H", "Content-Type: application/json", "-d", body, url}
end
M.parse_response = function(raw, host, port, model, api)
  local api0 = (api or "ollama")
  if (not raw or (raw == "")) then
    return nil, ("ollama [host:" .. tostring(host) .. ":" .. tostring(port) .. " model:" .. tostring(model) .. "] empty response")
  else
    local wrapper, _, err = json.decode(raw)
    if (err or (type(wrapper) ~= "table")) then
      return nil, ("ollama [host:" .. tostring(host) .. ":" .. tostring(port) .. " model:" .. tostring(model) .. "] malformed JSON response: " .. tostring(err))
    else
      local c1 = (wrapper.choices and wrapper.choices[1])
      local content
      if (api0 == "openai") then
        content = (c1 and c1.message and c1.message.content)
      else
        content = (wrapper.message and wrapper.message.content)
      end
      local api_err
      if (api0 == "openai") then
        api_err = (wrapper.error and (wrapper.error.message or tostring(wrapper.error)))
      else
        api_err = wrapper.error
      end
      if (type(content) ~= "string") then
        return nil, ("ollama [host:" .. tostring(host) .. ":" .. tostring(port) .. " model:" .. tostring(model) .. "] API error: " .. tostring((api_err or "missing content")))
      else
        local no_open = content:gsub("^%s*```[^\n]*\n?", "")
        local stripped = no_open:gsub("```%s*$", "")
        local trimmed = stripped:match("^%s*(.-)%s*$")
        local envelope, _0, inner_err = json.decode(trimmed)
        if (inner_err or (type(envelope) ~= "table")) then
          local _4_
          if (c1 and c1.finish_reason) then
            _4_ = (" (finish_reason=" .. tostring(c1.finish_reason) .. ")")
          else
            _4_ = ""
          end
          return nil, ("ollama [host:" .. tostring(host) .. ":" .. tostring(port) .. " model:" .. tostring(model) .. "] LLM response content is not valid JSON" .. _4_ .. ": " .. trimmed:sub(1, 200))
        else
          if not envelope.type then
            if (type(envelope.name) == "string") then
              envelope.type = "action"
            elseif (type(envelope.code) == "string") then
              envelope.type = "lua"
            elseif (type(envelope.text) == "string") then
              envelope.type = "answer"
            else
            end
          else
          end
          if not envelope.type then
            return nil, ("ollama [host:" .. tostring(host) .. ":" .. tostring(port) .. " model:" .. tostring(model) .. "] envelope missing 'type' field: " .. trimmed:sub(1, 200))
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
  local host = cfg.ollama.host
  local port = cfg.ollama.port
  local model = cfg.ollama.model
  local api = (cfg.ollama.api or "ollama")
  local function _13_(stdout, stderr, _, code)
    if (code ~= 0) then
      return on_error(string.format("ollama [host:%s:%d model:%s] curl failed (exit %d): %s", host, port, model, code, (stderr or "")))
    else
      local envelope, err = M.parse_response(stdout, host, port, model, api)
      if err then
        return on_error(err)
      else
        return on_response(envelope)
      end
    end
  end
  return awful.spawn.easy_async(cmd, _13_)
end
M.ping = function(cfg, on_success, on_fail)
  local awful = require("awful")
  local host = cfg.ollama.host
  local port = cfg.ollama.port
  local api = (cfg.ollama.api or "ollama")
  local endpoint
  if (api == "openai") then
    endpoint = "/v1/models"
  else
    endpoint = "/api/tags"
  end
  local url = string.format("http://%s:%d%s", host, port, endpoint)
  local function _17_(stdout, stderr, _, code)
    if (code ~= 0) then
      return on_fail(("Ollama unreachable at " .. host .. ":" .. tostring(port)))
    else
      return on_success(("Ollama connected at " .. host .. ":" .. tostring(port) .. " \226\128\148 " .. (stdout or "no models")))
    end
  end
  return awful.spawn.easy_async({"curl", "--silent", "--max-time", tostring(cfg.ollama.timeout), url}, _17_)
end
M.list_models = function(cfg, on_success, on_fail)
  local awful = require("awful")
  local host = cfg.ollama.host
  local port = cfg.ollama.port
  local api = (cfg.ollama.api or "ollama")
  local endpoint
  if (api == "openai") then
    endpoint = "/v1/models"
  else
    endpoint = "/api/tags"
  end
  local url = string.format("http://%s:%d%s", host, port, endpoint)
  local function _20_(stdout, stderr, _, code)
    if (code ~= 0) then
      return on_fail(("Ollama unreachable at " .. host .. ":" .. tostring(port)))
    else
      local models, _0, err = json.decode(stdout)
      if err then
        return on_fail(("Ollama [host:" .. host .. ":" .. port .. "] malformed response: " .. tostring(err)))
      else
        local names
        if (api == "openai") then
          local and_21_ = models.data
          if and_21_ then
            local _22_
            do
              local tbl_26_ = {}
              local i_27_ = 0
              for _1, m in ipairs(models.data) do
                local val_28_ = string.format("  - %s", m.id)
                if (nil ~= val_28_) then
                  i_27_ = (i_27_ + 1)
                  tbl_26_[i_27_] = val_28_
                else
                end
              end
              _22_ = tbl_26_
            end
            and_21_ = table.concat(_22_, "\n")
          end
          names = and_21_
        else
          local and_24_ = models.models
          if and_24_ then
            local _25_
            do
              local tbl_26_ = {}
              local i_27_ = 0
              for _1, m in ipairs(models.models) do
                local val_28_ = string.format("  - %s", m.name)
                if (nil ~= val_28_) then
                  i_27_ = (i_27_ + 1)
                  tbl_26_[i_27_] = val_28_
                else
                end
              end
              _25_ = tbl_26_
            end
            and_24_ = table.concat(_25_, "\n")
          end
          names = and_24_
        end
        return on_success((names or "No models available"))
      end
    end
  end
  return awful.spawn.easy_async({"curl", "--silent", "--max-time", tostring(cfg.ollama.timeout), url}, _20_)
end
return M
