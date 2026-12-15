-- vimado/spawn.lua — awful.spawn (with startup notification) plus the process's
-- exit: the insert keys tell a hand-off or a launcher_cmd's pick by it
-- (vimado/placement.exited, #264). awful.spawn passes no exit callback and one
-- can't be attached later, so the launch paths spawn through here. Runtime.
local M = {}

local watchers = {}  -- pid -> fn(reason, code)

-- cmd: string or argv; shell: run it with $SHELL -c (no startup
-- notification, as awful.spawn.with_shell). -> pid, snid | error string
function M.spawn(cmd, shell)
  if not cmd or cmd == "" then return "Error: No command to execute" end
  -- awful.util.shell's value; somewm has no awful.util
  if shell then cmd = { os.getenv("SHELL") or "/bin/sh", "-c", cmd } end
  local box = {}
  local pid, snid = awesome.spawn(cmd, not shell, false, false, false, function(reason, code)
    local fn = box.pid and watchers[box.pid]
    if box.pid then watchers[box.pid] = nil end
    if fn then fn(reason, code) end
  end)
  if type(pid) == "number" then box.pid = pid end
  return pid, snid
end

-- fn(reason, code) once `pid` (spawned through M.spawn) exits; nil fn drops
-- it. The exit comes from the main loop, so watching right after the spawn
-- can't miss it.
function M.on_exit(pid, fn)
  if pid then watchers[pid] = fn end
end

-- the pids above `pid`, nearest first (/proc/<pid>/stat); a few levels
-- cover a launcher script or a forking app
function M.ancestors(pid)
  local out = {}
  while pid and pid > 1 and #out < 8 do
    local f = io.open("/proc/" .. pid .. "/stat")
    if not f then break end
    pid = require("vimado.placement").parse_ppid(f:read("a"))
    f:close()
    out[#out + 1] = pid
  end
  return out
end

return M
