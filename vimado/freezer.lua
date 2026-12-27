-- vimado/freezer.lua — freeze/thaw the focused client's process (#169): mod+shift+z,
-- the palette row. SIGSTOP/SIGCONT through awesome.kill (synchronous, no fork:
-- presses can't reorder). Everything stopped is thawed when its last client
-- goes, on awesome exit and restart, and, after a crash, at the next setup()
-- from the pids saved in $XDG_RUNTIME_DIR/vimado/frozen. Runtime; the rules
-- are vimado.freeze.
local luacompat = require("vimado.luacompat")
local gears = require("gears")
local compat = require("vimado.compat")
local freeze = require("vimado.freeze")
local states = require("vimado.states")
local skin = require("vimado.skin")
local palette = require("vimado.palette")

local M = {}

local frozen = {}   -- pid -> its start time, for every process this module stopped
local own = {}      -- awesome's facts, read once

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local s = f:read("a"); f:close()
  return s
end

local function link(path)
  local ok, target = pcall(function()
    local Gio = require("lgi").Gio
    return Gio.File.new_for_path(path):query_info("standard::symlink-target", Gio.FileQueryInfoFlags.NONE)
      :get_symlink_target()
  end)
  return ok and target or nil
end

local function start_of(pid) return freeze.parse_start(read(("/proc/%d/stat"):format(pid))) end

local function trial() return not require("vimado.idle").may_act(os.getenv) end

local function state_file()
  local dir = os.getenv("XDG_RUNTIME_DIR")
  if not dir or dir == "" then return nil end
  return dir .. "/vimado", dir .. "/vimado/" .. freeze.state_name(trial(), os.getenv("DISPLAY"))
end

-- in a trial window, is `pid` a program of the machine around it? Everything
-- started inside inherits its display; what can't be read counts as outside
function M.outside(pid)
  if not trial() then return false end
  local name = compat.somewm and "WAYLAND_DISPLAY" or "DISPLAY"
  return not freeze.has_env(read(("/proc/%d/environ"):format(pid)), name, os.getenv(name))
end

-- keep the crash-safety file in step with `frozen`
local function persist()
  local dir, path = state_file()
  if not path then return end
  if next(frozen) == nil then os.remove(path); return end
  gears.filesystem.make_directories(dir)
  local f = io.open(path, "w")
  if f then f:write(freeze.format_state(frozen)); f:close() end
end

local function facts(c)
  if not own.pid then
    local stat = read("/proc/self/stat") or ""
    own.pid = luacompat.tointeger(tonumber(stat:match("^(%d+)")))
    own.uid = freeze.parse_uid(read("/proc/self/status"))
    own.ns = link("/proc/self/ns/pid")
    own.hostname = (read("/proc/sys/kernel/hostname") or ""):gsub("%s+$", "")
  end
  local pid = c.pid
  local f = { pid = pid, own_pid = own.pid, machine = c.machine, hostname = own.hostname,
    own_uid = own.uid, own_ns = own.ns }
  if luacompat.math_type(pid) == "integer" and pid > 1 then
    local comm = read(("/proc/%d/comm"):format(pid))
    f.comm = comm and comm:gsub("%s+$", "")
    f.uid = freeze.parse_uid(read(("/proc/%d/status"):format(pid)))
    f.ns = link(("/proc/%d/ns/pid"):format(pid))
    f.start = start_of(pid)
    f.outside = M.outside(pid)
  end
  return f
end

local function refuse(why)
  compat.notify{ title = "vimado", text = skin.text(palette.skin, "freeze_refused"):format(why) }
end

-- the dashed border cuts a hole in the bounding shape; without it the client
-- gets back the shape it asked for (awful.client.shape), not none
local function dash(c)
  if not c.valid then return end
  if not c.vimado_frozen then
    if c.vimado_frozen_shaped then
      c.vimado_frozen_shaped = nil
      require("awful.client.shape").update.all(c)
    end
    return
  end
  local cairo = require("lgi").cairo
  local bw, g = c.border_width, c:geometry()
  local W, H = g.width + 2 * bw, g.height + 2 * bw
  local surf = cairo.ImageSurface(cairo.Format.A1, W, H)
  local cr = cairo.Context(surf)
  cr:set_source_rgba(1, 1, 1, 1); cr:paint()
  cr:set_operator(cairo.Operator.CLEAR)
  for _, r in ipairs(states.dashes(g.width, g.height, bw, palette.px(6), palette.px(4))) do
    cr:rectangle(r[1], r[2], r[3], r[4])
  end
  cr:fill()
  c.shape_bounding = surf._native
  c.vimado_frozen_shaped = true
  surf:finish()
end

-- mark/unmark every client of the pid and repaint (vimado/init.lua listens)
local function mark(pid, on)
  for _, c in ipairs(freeze.group(client.get(), pid)) do
    c.vimado_frozen = on or nil
    c:emit_signal("property::vimado_frozen")
  end
end

local function cont(pid) return awesome.kill(pid, compat.unix_signal("SIGCONT")) end

-- SIGCONT a pid we froze: not when it died or was reused since (start time)
local function thaw_process(pid, start)
  if start_of(pid) ~= start then return end
  if not cont(pid) then gears.debug.print_warning(("vimado: SIGCONT to %d failed"):format(pid)) end
end

function M.thaw(pid)
  local start = frozen[pid]
  if not start then return end
  frozen[pid] = nil
  persist()
  thaw_process(pid, start)
  mark(pid, false)
end

-- every client of the focused client's process goes together
function M.toggle(c)
  if not c then return refuse("no pid") end
  local pid = c.pid
  if frozen[pid] then return M.thaw(pid) end
  local f = facts(c)
  local why = freeze.refusal(f)
  if why then return refuse(why) end
  if not awesome.kill(pid, compat.unix_signal("SIGSTOP")) then return refuse("kill failed") end
  frozen[pid] = f.start
  persist()
  mark(pid, true)
end

-- a frozen app can't answer WM_DELETE_WINDOW: thaw it, then ask it to close
function M.close(c)
  if c.pid then M.thaw(c.pid) end
  c:kill()
end

function M.setup()
  -- after a crash: thaw what the last awesome left stopped, whose start time
  -- still matches, then forget it
  local _, path = state_file()
  local left = path and freeze.parse_state(read(path)) or {}
  for pid, start in pairs(left) do thaw_process(pid, start) end
  if path then os.remove(path) end

  -- a pid shared by several clients stays frozen until the last one goes
  client.connect_signal(compat.signal("unmanage"), function(c)
    local pid = c.pid
    if pid and frozen[pid] and freeze.orphaned(client.get(), c) then M.thaw(pid) end
  end)
  -- a window of an already frozen process (a new one, or a re-managed one)
  client.connect_signal(compat.signal("manage"), function(c)
    local pid = c.pid
    if pid and frozen[pid] and start_of(pid) == frozen[pid] then
      c.vimado_frozen = true
      c:emit_signal("property::vimado_frozen")
    end
  end)
  -- exit and restart: nothing stays stopped
  awesome.connect_signal("exit", function()
    for pid, start in pairs(frozen) do thaw_process(pid, start) end
    frozen = {}
    persist()
  end)
  -- somewm has no awful.client.shape and reads no shape_bounding (clients stay
  -- rectangular): no dashes there, the frozen colour and titlebar word remain
  if compat.somewm then return end
  client.connect_signal("property::vimado_frozen", dash)
  -- awful.client.shape resets the bounding shape on resize: dash again after it
  for _, sig in ipairs({ "property::size", "property::border_width" }) do
    client.connect_signal(sig, function(c) if c.vimado_frozen then dash(c) end end)
  end
end

return M
