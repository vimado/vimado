-- vimado/freeze.lua — freeze/thaw a client's process (#169): what may be
-- signalled, which clients share it, the kill argv. Pure; vimado/freezer.lua
-- does the signalling. SIGSTOP parks a heavy app without closing it.
local F = {}

-- comm names (as /proc/<pid>/comm prints them: 15 chars at most) that are the
-- session, never an app: freezing one would wedge the screen, the lock or the
-- bus. awesome itself is refused by pid (own_pid), not by name.
F.PROTECTED = {
  "awesome", "Xorg", "Xephyr", "Xwayland", "systemd", "dbus-daemon", "dbus-broker",
  "xss-lock", "i3lock", "picom", "xsettingsd", "udiskie", "nm-applet",
  "polkit-gnome-authentication-agent-1",
}

local protected = {}
for _, name in ipairs(F.PROTECTED) do protected[name:sub(1, 15)] = true end

-- nil when `pid` may be stopped, else why not. pid <= 1 is refused outright:
-- kill(0) and kill(-1) signal whole groups, and 1 is init.
-- own_pid: awesome's pid; comm: the process's /proc comm (nil: unreadable)
function F.refusal(pid, own_pid, comm)
  if math.type(pid) ~= "integer" or pid <= 1 then return "no pid" end
  if pid == own_pid then return "awesome itself" end
  if comm and protected[comm:sub(1, 15)] then return "session process (" .. comm .. ")" end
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

local SIGNALS = { stop = "STOP", cont = "CONT" }

-- argv for kill(1), never a shell string: `kill -s STOP -- pid...`
function F.argv(sig, pids)
  local name = SIGNALS[sig]
  if not name then error("vimado.freeze: unknown signal " .. tostring(sig), 2) end
  local argv = { "kill", "-s", name, "--" }
  for _, pid in ipairs(pids) do
    if math.type(pid) ~= "integer" or pid <= 1 then
      error("vimado.freeze: refusing pid " .. tostring(pid), 2)
    end
    argv[#argv + 1] = tostring(pid)
  end
  if #pids == 0 then error("vimado.freeze: no pid", 2) end
  return argv
end

return F
