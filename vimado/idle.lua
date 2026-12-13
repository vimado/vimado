-- vimado/idle.lua — what happens after idle (#141): the DPMS blank, suspend after
-- the idle lock (from logind's session hints) and the critical-battery action;
-- on somewm the swayidle argv that replaces xset (#403).
-- Pure: no AwesomeWM requires.
local I = {}

-- xset argv for config.power.blank: one timeout for standby, suspend and off
-- (so the screen goes straight to off); 0 turns DPMS off. +dpms re-enables it
-- after an earlier blank = 0 or an Xorg Option "DPMS" "false".
function I.dpms_argv(blank)
  if blank == 0 then return { "xset", "-dpms" } end
  local s = tostring(blank)
  return { "xset", "+dpms", "dpms", s, s, s }
end

-- swayidle argv for somewm (#403), nil when there is nothing to watch.
-- o.idle: seconds to the lock (`o.lock`, a shell command), also logind's
-- IdleHint; o.blank: seconds to DPMS off (somewm-client), back on at activity;
-- 0 skips either. o.logind (I.may_act): logind's Lock signal and sleep lock
-- too, and the hint; never in a nested vimado, whose logind session is the
-- host's. -w: before-sleep's lock is up before the machine sleeps.
function I.swayidle_argv(o)
  local argv = { "swayidle", "-w" }
  if o.idle > 0 then
    table.insert(argv, "timeout")
    table.insert(argv, tostring(o.idle))
    table.insert(argv, o.lock)
  end
  if o.blank > 0 then
    for _, a in ipairs({ "timeout", tostring(o.blank), "somewm-client dpms off", "resume", "somewm-client dpms on" }) do
      table.insert(argv, a)
    end
  end
  if o.logind then
    for _, a in ipairs({ "lock", o.lock, "before-sleep", o.lock }) do table.insert(argv, a) end
    if o.idle > 0 then
      table.insert(argv, "idlehint")
      table.insert(argv, tostring(o.idle))
    end
  end
  if #argv == 2 then return nil end
  return argv
end

-- may this vimado suspend, hibernate or power off the machine? Not a nested or
-- capture one: VIMADO_SESSION=0 (Xephyr, capture) or VIMADO_NESTED=1 (Xephyr,
-- also with -s), which see the host's battery and logind session id.
function I.may_act(getenv)
  return getenv("VIMADO_SESSION") ~= "0" and getenv("VIMADO_NESTED") ~= "1"
end

-- a marker file under $XDG_RUNTIME_DIR/vimado/ that outlives a mod+ctrl+r
-- restart (the Lua state is rebuilt) but not a reboot; nil without the dir var
function I.state_path(getenv, name)
  local run = getenv("XDG_RUNTIME_DIR")
  if not run or run == "" then return nil end
  return ("%s/vimado/%s"):format(run, name)
end

-- the marker's first line, or nil (no path, no file)
function I.read_state(path)
  local f = path and io.open(path, "r")
  if not f then return nil end
  local v = f:read("l")
  f:close()
  return v
end

-- write v (a string), or remove the marker for nil. The vimado/ dir is
-- bin/vimado-session.sh's; without it the marker is just not kept.
function I.write_state(path, v)
  if not path then return end
  if v == nil then os.remove(path) return end
  local f = io.open(path, "w")
  if not f then return end
  f:write(v, "\n")
  f:close()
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
-- idle_only (somewm, #403): swaylock sets no LockedHint, and swayidle's hint
-- rises with the idle lock, so the idle hint alone stands for both.
function I.suspend_due(props, now, after, fired_since, idle_only)
  if after <= 0 or not (props.idle and (props.locked or idle_only) and props.since) then return false end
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
