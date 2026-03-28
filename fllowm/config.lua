-- fllowm/config.lua
local M = {}

M.defaults = {
  ollama = {
    host          = "127.0.0.1",
    port          = 11434,
    model         = "qwen2.5:3b",
    timeout       = 30,
    history_limit = 20,
  },
  keybinding = { "Mod4", "F1" },
  widget = {
    type   = "simple",
    width  = 600,
    height = 400,
  },
  spec_path = nil,
}

-- Deep merge: user values override defaults; nested tables are merged, not replaced.
function M.merge(user)
  local cfg = {}
  -- ollama
  cfg.ollama = {}
  for k, v in pairs(M.defaults.ollama) do cfg.ollama[k] = v end
  if user.ollama then
    for k, v in pairs(user.ollama) do cfg.ollama[k] = v end
  end
  -- widget
  cfg.widget = {}
  for k, v in pairs(M.defaults.widget) do cfg.widget[k] = v end
  if user.widget then
    for k, v in pairs(user.widget) do cfg.widget[k] = v end
  end
  -- flat fields
  cfg.keybinding = user.keybinding or M.defaults.keybinding
  cfg.spec_path  = user.spec_path  -- nil is valid (use bundled)
  return cfg
end

-- Returns error string on failure, nil on success.
function M.validate(cfg)
  if type(cfg.keybinding) ~= "table" then
    return "config error: keybinding must be a table, e.g. { modkey, 'F1' }"
  end
  if type(cfg.ollama.port) ~= "number" or cfg.ollama.port < 1 or cfg.ollama.port > 65535 then
    return "config error: ollama.port must be 1–65535"
  end
  if type(cfg.ollama.timeout) ~= "number" or cfg.ollama.timeout <= 0 then
    return "config error: ollama.timeout must be > 0"
  end
  if type(cfg.ollama.history_limit) ~= "number" or cfg.ollama.history_limit < 1 then
    return "config error: ollama.history_limit must be >= 1"
  end
  local wtype = cfg.widget and cfg.widget.type
  if wtype ~= "simple" and wtype ~= "full" then
    return "config error: widget.type must be 'simple' or 'full'"
  end
  return nil
end

return M
