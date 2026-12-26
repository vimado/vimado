-- vimado/ai/config.lua — the `ai` table of the user's config: defaults, merge,
-- validation (docs/ai.md#configuration). Pure.
local M = {}

M.defaults = {
  ollama = {
    host = "127.0.0.1",
    port = 11434,
    model = "qwen2.5:3b",
    timeout = 30,
    history_limit = 20,
    api = "ollama",
    max_tokens = 1024,
  },
  keybinding = { "Mod4", "g" },
  -- vimado has no wibar slot for the simple prompt: default to the floating panel
  widget = { type = "full", width = 600, height = 400 },
  spec_path = nil,
}

-- a non-table override is kept as it is, so validate can name it
local function merge_section(defaults, over)
  if over ~= nil and type(over) ~= "table" then return over end
  local out = {}
  for k, v in pairs(defaults) do out[k] = v end
  for k, v in pairs(over or {}) do out[k] = v end
  return out
end

function M.merge(user)
  return {
    ollama = merge_section(M.defaults.ollama, user.ollama),
    widget = merge_section(M.defaults.widget, user.widget),
    keybinding = user.keybinding or M.defaults.keybinding,
    spec_path = user.spec_path,
  }
end

-- nil when `cfg` (merged) is usable, else what is wrong with it
function M.validate(cfg)
  local ollama, widget, kb = cfg.ollama, cfg.widget, cfg.keybinding
  if type(ollama) ~= "table" then
    return "config error: ollama must be a table, e.g. { model = 'qwen2.5:3b' }"
  end
  if type(widget) ~= "table" then
    return "config error: widget must be a table, e.g. { type = 'full' }"
  end
  if type(kb) ~= "table" or type(kb[1]) ~= "string" or type(kb[2]) ~= "string" then
    return "config error: keybinding must be a table, e.g. { modkey, 'F1' }"
  end
  if type(ollama.port) ~= "number" or ollama.port < 1 or ollama.port > 65535 then
    return "config error: ollama.port must be 1–65535"
  end
  if type(ollama.timeout) ~= "number" or ollama.timeout <= 0 then
    return "config error: ollama.timeout must be > 0"
  end
  if type(ollama.history_limit) ~= "number" or ollama.history_limit < 1 then
    return "config error: ollama.history_limit must be >= 1"
  end
  if widget.type ~= "simple" and widget.type ~= "full" then
    return "config error: widget.type must be 'simple' or 'full'"
  end
  if ollama.api ~= "ollama" and ollama.api ~= "openai" then
    return "config error: ollama.api must be 'ollama' or 'openai'"
  end
  return nil
end

return M
