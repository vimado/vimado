-- vimado/lock.lua — the i3lock colour for vimado-xss-lock.service, from
-- vimado/tokens.lua: surface-0, the ground kitty draws on too; and the command
-- the lock button runs.
-- Pure: no AwesomeWM requires.
local L = {}

local tokens = require("vimado.tokens")

-- theme id -> "rrggbb" (i3lock --color takes no #)
function L.color(id)
  local th = tokens.themes[id]
  if not th then error(("lock: unknown theme '%s'"):format(tostring(id)), 0) end
  return (th.surface_0:gsub("^#", ""))
end

-- xset argv for config.power.idle: the X screensaver timeout xss-lock locks on
-- (#85); 0 turns the screensaver off
function L.idle_argv(idle)
  if idle == 0 then return { "xset", "s", "off" } end
  return { "xset", "s", tostring(idle), tostring(idle) }
end

-- the lock button's shell command: config.power.lock, except that the default
-- (loginctl lock-session) needs a logind session. Without one (a lingering xpra
-- unit, #88) logind refuses, and xss-lock 0.4 aborts on any lock, so run i3lock.
function L.command(cmd, session_id, theme_id)
  if cmd ~= "loginctl lock-session" or (session_id or "") ~= "" then return cmd end
  return "i3lock --color=" .. L.color(theme_id)
end

return L
