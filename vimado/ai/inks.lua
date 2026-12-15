-- vimado/ai/inks.lua — the ai inks the chat and the pill paint in: theme.lua's
-- theme.ai (`beautiful.ai`) over the palette's fallback, so every field they
-- read is set. Pure.
local fallback = require("vimado.palette").ai_fallback.ai

return function(theme_ai)
  local out = {}
  for k, v in pairs(fallback) do out[k] = v end
  for k, v in pairs(theme_ai or {}) do out[k] = v end
  return out
end
