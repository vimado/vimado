-- vimado/lock.lua — the lockers' colours from vimado/tokens.lua (i3lock's one for
-- vimado-xss-lock.service, swaylock's options on somewm, #404), on surface-0, the
-- ground kitty draws on too; and the command the lock button runs.
-- Pure: no AwesomeWM requires.
local L = {}

local tokens = require("vimado.tokens")

local function theme(id)
  return tokens.themes[id] or error(("lock: unknown theme '%s'"):format(tostring(id)), 0)
end

-- theme id -> "rrggbb" (i3lock --color takes no #)
function L.color(id)
  return (theme(id).surface_0:gsub("^#", ""))
end

-- swaylock colour option (less its "-color") -> token. The indicator: a ring
-- around an inside disc, with one look per state.
local SWAYLOCK = {
  { "inside", "surface_1" }, { "inside-clear", "surface_1" }, { "inside-caps-lock", "surface_1" },
  { "inside-ver", "surface_1" }, { "inside-wrong", "surface_1" },
  { "ring", "border_strong" }, { "ring-clear", "warn" }, { "ring-caps-lock", "warn" },
  { "ring-ver", "info" }, { "ring-wrong", "danger" },
  { "line", "surface_0" }, { "line-clear", "surface_0" }, { "line-caps-lock", "surface_0" },
  { "line-ver", "surface_0" }, { "line-wrong", "surface_0" },
  { "text", "fg_1" }, { "text-clear", "warn" }, { "text-caps-lock", "warn" },
  { "text-ver", "info" }, { "text-wrong", "danger" },
  { "key-hl", "accent" }, { "bs-hl", "danger" },
  { "caps-lock-key-hl", "warn" }, { "caps-lock-bs-hl", "danger" },
  { "separator", "surface_0" },
  { "layout-bg", "surface_1" }, { "layout-border", "border_strong" }, { "layout-text", "fg_1" },
}

-- theme id -> the somewm locker's argv: the lock button and swayidle (#403) run
-- it. -f returns once the screen is locked (swayidle -w, before-sleep). No arg
-- holds a space or a shell metacharacter, so a joined string is safe.
function L.argv(id)
  local argv = { "swaylock", "-f", "--ignore-empty-password", "--color=" .. L.color(id) }
  local th = theme(id)
  for _, o in ipairs(SWAYLOCK) do
    argv[#argv + 1] = ("--%s-color=%s"):format(o[1], (th[o[2]]:gsub("^#", "")))
  end
  return argv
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
-- On somewm the default runs swaylock itself: lock-session would need swayidle
-- listening, which the button shouldn't depend on.
function L.command(cmd, session_id, theme_id, somewm)
  if cmd ~= "loginctl lock-session" then return cmd end
  if somewm then return table.concat(L.argv(theme_id), " ") end
  if (session_id or "") ~= "" then return cmd end
  return "i3lock --color=" .. L.color(theme_id)
end

return L
