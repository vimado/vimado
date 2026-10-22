local M = {}
M.defaults = {ollama = {host = "127.0.0.1", port = 11434, model = "qwen2.5:3b", timeout = 30, history_limit = 20, api = "ollama"}, keybinding = {"Mod4", "g"}, widget = {type = "simple", width = 600, height = 400}, spec_path = nil}
M.merge = function(user)
  local cfg = {}
  cfg.ollama = {}
  for k, v in pairs(M.defaults.ollama) do
    cfg.ollama[k] = v
  end
  if user.ollama then
    for k, v in pairs(user.ollama) do
      cfg.ollama[k] = v
    end
  else
  end
  cfg.widget = {}
  for k, v in pairs(M.defaults.widget) do
    cfg.widget[k] = v
  end
  if user.widget then
    for k, v in pairs(user.widget) do
      cfg.widget[k] = v
    end
  else
  end
  cfg.keybinding = (user.keybinding or M.defaults.keybinding)
  cfg.spec_path = user.spec_path
  return cfg
end
M.validate = function(cfg)
  local wtype = (cfg.widget and cfg.widget.type)
  local api = cfg.ollama.api
  if (type(cfg.keybinding) ~= "table") then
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
return M
