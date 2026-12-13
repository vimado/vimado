-- vimado/autosuspend.lua — config.power.suspend_after (#141): run power.suspend
-- once the idle lock has held for that long. An X session has a logind idle
-- hint only while vimado-xss-lock.service runs (#40, spike S2), so this reads
-- awesome's own session's hints; no session (lingering xpra, #88), no poller.
-- On somewm swayidle's idlehint sets the hint with the idle lock and swaylock
-- sets no LockedHint, so the idle hint alone counts (#403).
local awful = require("awful")
local gears = require("gears")
local compat = require("vimado.compat")
local config = require("vimado.config")
local idle = require("vimado.idle")

local A = {}
A.INTERVAL = 60

local timer, warned, fired_mem

local function warn(msg)
  if warned then return end
  warned = true
  gears.debug.print_warning("vimado.autosuspend: " .. msg)
end

-- true when the poller runs; idempotent (a reload keeps the one timer)
function A.start()
  if timer then return true end
  -- a nested/capture vimado shares the host's session id and must never
  -- suspend the host
  if config.power.suspend_after <= 0 or not idle.may_act(os.getenv) then return false end
  local id = os.getenv("XDG_SESSION_ID") or ""
  if id == "" then
    warn("no logind session (XDG_SESSION_ID unset); power.suspend_after not applied")
    return false
  end
  -- the idle period it last fired on, kept across mod+ctrl+r: logind still
  -- reports it after resume, and a restart must not suspend again
  local marker = idle.state_path(os.getenv, "suspend-fired")
  local argv = { "loginctl", "show-session", id, "-p", "IdleHint", "-p", "LockedHint", "-p", "IdleSinceHint" }
  timer = gears.timer{ timeout = A.INTERVAL, autostart = true, callback = function()
    awful.spawn.easy_async(argv, function(out, err, _, code)
      if code ~= 0 then
        warn(("loginctl show-session %s failed (%s): %s"):format(id, tostring(code), err))
        return
      end
      -- a video playing behind the lock (#146)
      if require("vimado.screensaver").active() then return end
      local p = idle.session_props(out)
      -- %.17g round-trips the double; in memory too, in case the dir is missing
      local fired = tonumber(idle.read_state(marker) or "") or fired_mem
      if idle.suspend_due(p, os.time(), config.power.suspend_after, fired, compat.somewm) then
        fired_mem = p.since
        idle.write_state(marker, ("%.17g"):format(p.since))
        awful.spawn.with_shell(config.power.suspend)
      end
    end)
  end }
  return true
end

return A
