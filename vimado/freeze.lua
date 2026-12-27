-- vimado/freeze.lua — freeze/thaw a client's process (#169): what may be
-- signalled, which clients share it, the /proc parsers. Pure; vimado/freezer.lua
-- reads /proc and signals. SIGSTOP parks a heavy app without closing it.
local luacompat = require("vimado.luacompat")
local F = {}

-- comm names (as /proc/<pid>/comm prints them: 15 chars at most): the last line
-- of defence. Session and system daemons, never an app: freezing one would
-- wedge the screen, the lock, the bus, the audio or the keys. awesome itself
-- is refused by pid, not by name.
F.PROTECTED = {
  "awesome", "Xorg", "Xephyr", "Xvfb", "Xwayland", "xpra", "systemd", "dbus-daemon", "dbus-broker",
  "xss-lock", "i3lock", "picom", "xsettingsd", "udiskie", "nm-applet",
  "polkit-gnome-authentication-agent-1",
  "pipewire", "wireplumber", "pulseaudio", "gpg-agent", "ssh-agent", "gnome-keyring-daemon", "sshd",
}

local protected = {}
for _, name in ipairs(F.PROTECTED) do protected[name:sub(1, 15)] = true end

-- c.pid is whatever the client wrote in _NET_WM_PID: an ssh -X window from
-- another host or a container app names an unrelated local process. So the
-- pid is only trusted once /proc agrees it is ours; every unknown refuses.
-- facts: { pid, own_pid, machine (c.machine), hostname, comm, uid, own_uid,
-- ns, own_ns (pid namespace links), start (stat field 22), outside (a trial
-- window's own display isn't the process's) }, nil = unreadable
-- -> nil when `pid` may be stopped, else why not. pid <= 1 is refused
-- outright: kill(0) and kill(-1) signal whole groups, and 1 is init.
function F.refusal(f)
  local pid = f.pid
  if luacompat.math_type(pid) ~= "integer" or pid <= 1 then return "no pid" end
  if pid == f.own_pid then return "awesome itself" end
  if f.machine and f.machine ~= "" and not F.same_host(f.machine, f.hostname) then
    return "client of another host"
  end
  if not (f.comm and f.uid and f.start) then return "process not readable" end
  if not f.own_uid or f.uid ~= f.own_uid then return "not your process" end
  if not (f.ns and f.own_ns) or f.ns ~= f.own_ns then return "other pid namespace" end
  if f.outside then return "not in this trial window" end
  if protected[f.comm:sub(1, 15)] then return "session process (" .. f.comm .. ")" end
end

-- WM_CLIENT_MACHINE vs the kernel hostname: equal, or the same first label
-- (one side may be the FQDN)
function F.same_host(machine, hostname)
  if not hostname or hostname == "" then return false end
  local function head(s) return s:match("^[^.]*"):lower() end
  return machine == hostname or head(machine) == head(hostname) or machine == "localhost"
end

-- /proc/<pid>/stat -> start time in clock ticks (field 22), the pid's
-- identity: a reused pid has another one. comm (field 2) may hold spaces and
-- parens, so count from the last ")".
function F.parse_start(stat)
  local rest = tostring(stat or ""):match("^.*%)%s+(.*)$")
  if not rest then return nil end
  local n, v = 0
  for field in rest:gmatch("%S+") do
    n = n + 1
    if n == 20 then v = field break end  -- rest starts at field 3 (state)
  end
  return luacompat.tointeger(tonumber(v))
end

-- /proc/<pid>/status -> real uid
function F.parse_uid(status)
  return luacompat.tointeger(tonumber(tostring(status or ""):match("\nUid:%s*(%d+)")
    or tostring(status or ""):match("^Uid:%s*(%d+)")))
end

-- does /proc/<pid>/environ hold name=value? nil = unreadable or unset: no
function F.has_env(environ, name, value)
  if not (environ and value) then return false end
  return ("\0" .. environ .. "\0"):find(("\0%s=%s\0"):format(name, value), 1, true) ~= nil
end

-- every live client in `clients` that runs in process `pid`
function F.group(clients, pid)
  local out = {}
  for _, c in ipairs(clients) do
    if c.valid ~= false and c.pid == pid then out[#out + 1] = c end
  end
  return out
end

-- true when no other client keeps `gone`'s process: it is time to thaw it.
-- A pid shared by several clients stays frozen until its last client goes.
function F.orphaned(clients, gone)
  for _, c in ipairs(clients) do
    if c ~= gone and c.valid ~= false and c.pid == gone.pid then return false end
  end
  return true
end

-- the state file's name. A trial window shares the runtime dir with the real
-- session: under the same name its start would thaw what is frozen there
function F.state_name(trial, display)
  if not trial then return "frozen" end
  return "frozen-" .. tostring(display or ""):gsub("^.*:", ""):gsub("[^%w._-]", "_")
end

-- the pids still frozen when awesome died (or restarted), one "pid start"
-- per line in $XDG_RUNTIME_DIR/vimado/frozen: setup() thaws those whose start
-- time still matches. { [pid] = start } <-> text, sorted for a stable file.
function F.format_state(frozen)
  local pids = {}
  for pid in pairs(frozen) do pids[#pids + 1] = pid end
  table.sort(pids)
  local out = {}
  for _, pid in ipairs(pids) do out[#out + 1] = ("%d %d\n"):format(pid, frozen[pid]) end
  return table.concat(out)
end

function F.parse_state(text)
  local out = {}
  for a, b in tostring(text or ""):gmatch("(%d+) (%d+)") do
    local pid, start = luacompat.tointeger(tonumber(a)), luacompat.tointeger(tonumber(b))
    if pid and pid > 1 and start then out[pid] = start end
  end
  return out
end

return F
