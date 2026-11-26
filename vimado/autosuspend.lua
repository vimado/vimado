-- vimado/autosuspend.lua — config.power.suspend_after (#141): run power.suspend
-- once the idle lock has held for that long. An X session has a logind idle
-- hint only while vimado-xss-lock.service runs (#40, spike S2), so this reads
-- awesome's own session's hints; no session (lingering xpra, #88), no poller.
local awful = require("awful")
local gears = require("gears")
local config = require("vimado.config")
local idle = require("vimado.idle")

local A = {}
A.INTERVAL = 60

local timer, fired_since

-- true when the poller runs; idempotent (a reload keeps the one timer)
function A.start()
  if timer then return true end
  local id = os.getenv("XDG_SESSION_ID") or ""
  -- VIMADO_SESSION=0: a nested/capture vimado shares the host's session id and
  -- must never suspend the host
  if config.power.suspend_after <= 0 or id == "" or os.getenv("VIMADO_SESSION") == "0" then
    return false
  end
  local argv = { "loginctl", "show-session", id, "-p", "IdleHint", "-p", "LockedHint", "-p", "IdleSinceHint" }
  timer = gears.timer{ timeout = A.INTERVAL, autostart = true, callback = function()
    awful.spawn.easy_async(argv, function(out, _, _, code)
      if code ~= 0 then return end
      local p = idle.session_props(out)
      if idle.suspend_due(p, os.time(), config.power.suspend_after, fired_since) then
        fired_since = p.since
        awful.spawn.with_shell(config.power.suspend)
      end
    end)
  end }
  return true
end

return A
