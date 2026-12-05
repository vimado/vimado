-- vimado/spawn.lua — awful.spawn (with startup notification) plus the process's
-- exit: the insert keys tell a hand-off or a launcher_cmd's pick by it
-- (vimado/placement.exited, #264). awful.spawn passes no exit callback and one
-- can't be attached later, so the launch paths spawn through here. Runtime.
local M = {}

local watchers = {}  -- pid -> fn(reason, code)

-- cmd: string or argv; shell: run it with awful.util.shell -c (no startup
-- notification, as awful.spawn.with_shell). -> pid, snid | error string
function M.spawn(cmd, shell)
  if not cmd or cmd == "" then return "Error: No command to execute" end
  if shell then cmd = { require("awful.util").shell, "-c", cmd } end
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

return M
