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

-- a launch that didn't start says so (#507): nothing else would show
function M.failed(err)
  require("vimado.compat").notify{ preset = require("naughty").config.presets.critical,
    title = "vimado · launch", text = require("gears").string.xml_escape(tostring(err)) }
end

-- M.spawn for a user's pick: toasts when the program can't start
function M.run(cmd)
  local pid, snid = M.spawn(cmd)
  if type(pid) ~= "number" then M.failed(pid) end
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

-- the working directory of the focused client when it is a terminal (#711): the
-- foreground process of c.pid's shell (vimado/termcwd.foreground), its /proc cwd. nil otherwise.
function M.terminal_cwd(c, terminal)
  local termcwd = require("vimado.termcwd")
  if not (c and c.valid and c.pid and termcwd.is_terminal(c.class, terminal)) then return nil end
  local function slurp(path)
    local f = io.open(path)
    if not f then return nil end
    local text = f:read("a")
    f:close()
    return text
  end
  local pid = termcwd.foreground(c.pid,
    function(p) return slurp(("/proc/%d/task/%d/children"):format(p, p)) end,
    function(p) return slurp(("/proc/%d/stat"):format(p)) end)
  if not pid then return nil end
  local GLib = require("lgi").GLib
  return termcwd.dir(GLib.file_read_link(("/proc/%d/cwd"):format(pid)), nil)
end

-- the argv of a new terminal (`terminal` plus `tail`, e.g. `-e prog`): with
-- `terminal_cwd` on, in client `c`'s terminal directory, else in $HOME (#711).
-- nil when the knob is off: the caller starts `terminal` as before.
function M.terminal_argv(c, tail)
  local cfg = require("vimado.config")
  if not cfg.terminal_cwd then return nil end
  local termcwd = require("vimado.termcwd")
  local dir = termcwd.dir(M.terminal_cwd(c, cfg.terminal), os.getenv("HOME") or "/")
  return termcwd.argv(cfg.terminal, dir, tail)
end

-- open a terminal (the `terminal` command line) in the focused terminal's
-- directory (M.terminal_argv). -> M.run's pid, snid
function M.terminal(c)
  return M.run(M.terminal_argv(c or client.focus) or require("vimado.config").terminal)
end

-- is this the session's first start, not a restart (vimado/autostart.lua)? Asks
-- once: it leaves the marker that makes the next answer no. A marker that can't
-- be kept is a no too: starting nothing beats starting it all on every restart.
function M.first_start()
  local autostart, idle = require("vimado.autostart"), require("vimado.idle")
  local f = io.open("/proc/self/stat", "r")
  local id = autostart.id(f and f:read("a"))
  if f then f:close() end
  local path = autostart.path(os.getenv)
  if id and not autostart.fresh(idle.read_state(path), id) then return false end
  if id and path then
    require("gears").filesystem.make_directories((path:gsub("/[^/]*$", "")))
    idle.write_state(path, id)
    if idle.read_state(path) == id then return true end
  end
  require("gears").debug.print_warning("vimado: autostart: can't keep a marker in $XDG_RUNTIME_DIR/vimado: nothing started")
  return false
end

-- config.autostart: a string by the shell, an argv as it is. One that can't
-- start is toasted, the others still run.
function M.autostart(list)
  local failed = {}
  for _, cmd in ipairs(list) do
    local pid = M.spawn(cmd, type(cmd) == "string")
    if type(pid) ~= "number" then failed[#failed + 1] = tostring(pid) end
  end
  if #failed == 0 then return end
  local text = table.concat(failed, "\n")
  require("gears").debug.print_warning("vimado: autostart: " .. text)
  require("vimado.compat").notify{ preset = require("naughty").config.presets.critical,
    title = "vimado · autostart", text = text }
end

return M
