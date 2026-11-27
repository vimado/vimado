-- vimado/freezer.lua — freeze/thaw the focused client's process (#169): mod+shift+z,
-- the palette row. SIGSTOP/SIGCONT through kill(1) with argv only. Everything
-- stopped is thawed when its last client goes and when awesome exits or
-- restarts, so nothing stays stopped. Runtime; the rules are vimado.freeze.
local awful = require("awful")
local gears = require("gears")
local naughty = require("naughty")
local freeze = require("vimado.freeze")
local states = require("vimado.states")
local skin = require("vimado.skin")
local palette = require("vimado.palette")

local M = {}

local frozen = {}   -- pid -> true, for every process this module stopped
local own_pid

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local s = f:read("l"); f:close()
  return s
end

local function awesome_pid()
  if not own_pid then own_pid = math.tointeger(tonumber((read("/proc/self/stat") or ""):match("^(%d+)"))) end
  return own_pid
end

local function comm_of(pid) return read(("/proc/%d/comm"):format(pid)) end

local function refuse(why)
  naughty.notify{ title = "vimado", text = skin.text(palette.skin, "freeze_refused"):format(why) }
end

-- mark/unmark every client of the pids and repaint (vimado/init.lua listens)
local function mark(pids, on)
  for _, c in ipairs(client.get()) do
    if pids[c.pid] then
      c.vimado_frozen = on or nil
      c:emit_signal("property::vimado_frozen")
    end
  end
end

local function signal(sig, pid, done, failed)
  awful.spawn.easy_async(freeze.argv(sig, { pid }), function(_, err, _, code)
    if code == 0 then return done() end
    gears.debug.print_warning(("vimado: kill %s %d failed: %s"):format(sig, pid, ((err or ""):gsub("%s+$", ""))))
    if failed then failed() end
  end)
end

function M.thaw(pid)
  if not frozen[pid] then return end
  frozen[pid] = nil
  -- a process that already died answers ESRCH: nothing to mark then either
  signal("cont", pid, function() end)
  mark({ [pid] = true }, false)
end

-- every client of the focused client's process goes together
function M.toggle(c)
  local pid = c and c.pid
  if frozen[pid] then return M.thaw(pid) end
  local why = freeze.refusal(pid, awesome_pid(), pid and comm_of(pid))
  if why then return refuse(why) end
  frozen[pid] = true
  signal("stop", pid, function() mark({ [pid] = true }, true) end, function() frozen[pid] = nil end)
end

function M.setup()
  -- a pid shared by several clients stays frozen until the last one goes
  client.connect_signal("unmanage", function(c)
    local pid = c.pid
    if pid and frozen[pid] and freeze.orphaned(client.get(), c) then M.thaw(pid) end
  end)
  -- one kill for all pids; spawned, not awaited: awesome is going away
  awesome.connect_signal("exit", function()
    local pids = {}
    for pid in pairs(frozen) do pids[#pids + 1] = pid end
    if #pids > 0 then awful.spawn(freeze.argv("cont", pids), false) end
  end)
  -- frozen: dashed border (gaps cut from the bounding shape) + the border colour
  local function dash(c)
    if not c.valid then return end
    if not c.vimado_frozen then
      if c.vimado_frozen_shaped then c.vimado_frozen_shaped = nil; c.shape_bounding = nil end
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
  client.connect_signal("property::vimado_frozen", dash)
  -- awful.client.shape resets the bounding shape on resize: dash again after it
  client.connect_signal("property::size", function(c) if c.vimado_frozen then dash(c) end end)
  client.connect_signal("property::border_width", function(c) if c.vimado_frozen then dash(c) end end)
end

return M
