local M = {}
M.defaults = {ollama = {host = "127.0.0.1", port = 11434, model = "qwen2.5:3b", timeout = 30, history_limit = 20, api = "ollama"}, keybinding = {"Mod4", "g"}, widget = {type = "full", width = 600, height = 400}, spec_path = nil}
local function merge_section(defaults, over)
  if ((over ~= nil) and (type(over) ~= "table")) then
    return over
  else
    local out = {}
    for k, v in pairs(defaults) do
      out[k] = v
    end
    for k, v in pairs((over or {})) do
      out[k] = v
    end
    return out
  end
end
M.merge = function(user)
  local cfg = {}
  cfg.ollama = merge_section(M.defaults.ollama, user.ollama)
  cfg.widget = merge_section(M.defaults.widget, user.widget)
  cfg.keybinding = (user.keybinding or M.defaults.keybinding)
  cfg.spec_path = user.spec_path
  return cfg
end
local function validate_fields(cfg)
  local wtype = cfg.widget.type
  local api = cfg.ollama.api
  local kb = cfg.keybinding
  if ((type(kb) ~= "table") or (type(kb[1]) ~= "string") or (type(kb[2]) ~= "string")) then
    return "config error: keybinding must be a table, e.g. { modkey, 'F1' }"
  elseif ((type(cfg.ollama.port) ~= "number") or (cfg.ollama.port < 1) or (cfg.ollama.port > 65535)) then
    return "config error: ollama.port must be 1\226\128\14765535"
  elseif ((type(cfg.ollama.timeout) ~= "number") or (cfg.ollama.timeout <= 0)) then
    return "config error: ollama.timeout must be > 0"
  elseif ((type(cfg.ollama.history_limit) ~= "number") or (cfg.ollama.history_limit < 1)) then
    return "config error: ollama.history_limit must be >= 1"
  elseif ((wtype ~= "simple") and (wtype ~= "full")) then
    return "config error: widget.type must be 'simple' or 'full'"
  elseif ((api ~= "ollama") and (api ~= "openai")) then
    return "config error: ollama.api must be 'ollama' or 'openai'"
  else
    return nil
  end
end
M.validate = function(cfg)
  if (type(cfg.ollama) ~= "table") then
    return "config error: ollama must be a table, e.g. { model = 'qwen2.5:3b' }"
  elseif (type(cfg.widget) ~= "table") then
    return "config error: widget must be a table, e.g. { type = 'full' }"
  else
    return validate_fields(cfg)
  end
end
return M
