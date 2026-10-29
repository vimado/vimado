-- vimado/lock.lua — the i3lock colour for vimado-xss-lock.service, from
-- vimado/tokens.lua: surface-0, the ground kitty draws on too.
-- Pure: no AwesomeWM requires.
local L = {}

local tokens = require("vimado.tokens")

-- theme id -> "rrggbb" (i3lock --color takes no #)
function L.color(id)
  local th = tokens.themes[id]
  if not th then error(("lock: unknown theme '%s'"):format(tostring(id)), 0) end
  return (th.surface_0:gsub("^#", ""))
end

return L
