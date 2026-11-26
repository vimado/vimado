-- vimado/idle.lua — what happens after idle (#141): the DPMS blank, suspend after
-- the idle lock (from logind's session hints) and the critical-battery action.
-- Pure: no AwesomeWM requires.
local I = {}

-- xset argv for config.power.blank: one timeout for standby, suspend and off
-- (so the screen goes straight to off); 0 turns DPMS off
function I.dpms_argv(blank)
  if blank == 0 then return { "xset", "-dpms" } end
  local s = tostring(blank)
  return { "xset", "dpms", s, s, s }
end

-- `xset q` output -> whether the server has DPMS. On a server without it
-- (Xephyr, Xvfb, xpra) `xset dpms ...` prints usage and still exits 0, so the
-- exit code can't tell (#40, spike S2).
function I.has_dpms(xset_q)
  xset_q = xset_q or ""
  if xset_q:find("does not have the DPMS Extension", 1, true) then return false end
  return xset_q:match("\nDPMS %(") ~= nil or xset_q:match("^DPMS %(") ~= nil
end

-- `loginctl show-session ID -p IdleHint -p LockedHint -p IdleSinceHint` ->
-- { idle, locked, since = seconds (realtime) | nil }
function I.session_props(out)
  local p = {}
  for k, v in (out or ""):gmatch("(%w+)=([^\n]*)") do p[k] = v end
  local us = tonumber(p.IdleSinceHint or "")
  return { idle = p.IdleHint == "yes", locked = p.LockedHint == "yes",
           since = (us and us > 0) and us / 1e6 or nil }
end

-- suspend now? Idle and locked for `after` seconds (0 = never), once per idle
-- period: after resume logind can still report the same idle period, which
-- must not suspend again, so the caller passes the `since` it last fired on.
function I.suspend_due(props, now, after, fired_since)
  if after <= 0 or not (props.idle and props.locked and props.since) then return false end
  if props.since == fired_since then return false end
  return now - props.since >= after
end

-- config.power.critical_action -> shell command (nil for false): suspend and
-- poweroff reuse the power dialog's commands, so an override applies to both
function I.critical_command(action, power)
  if action == "suspend" then return power.suspend end
  if action == "poweroff" then return power.shutdown end
  if action == "hibernate" then return "systemctl hibernate" end
  return nil
end

return I
