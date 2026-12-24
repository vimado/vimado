-- vimado/oskext.lua — the external on-screen keyboard of `osk = { cmd }` (#466, ADR 0026):
-- starts it on the first show, shows and hides it by the steps of vimado/oskcmd.lua
-- (wvkbd: SIGUSR2 / SIGUSR1; Onboard: its D-Bus Show / Hide, else the process is
-- stopped and started again). Onboard's theme is installed and applied at start().
-- vimado draws nothing then. The toggles (#464) call M.toggle(); this adds no key,
-- button or palette command. Runtime (awful); everything happens inside functions.
local M = {}

local pid, shown = nil, false

local function cfg() return require("vimado.config").osk end

function M.enabled() return require("vimado.oskcmd").cmd(cfg()) ~= nil end
function M.visible() return shown end

-- the shown keyboard's screen box, for the palette's outside-press grab (#805):
-- its X client's geometry while visible, nil otherwise. Best-effort: a keyboard
-- that sets no _NET_WM_PID (wvkbd does not have to) or is not a managed client
-- is treated as absent, and the palette closes as before.
function M.box()
  if not shown or not pid then return nil end
  for _, c in ipairs(client.get()) do
    if c.pid == pid and c:isvisible() then
      local g = c:geometry()
      return { x = g.x, y = g.y, width = g.width, height = g.height, kind = "ext" }
    end
  end
  return nil
end

local function warn(msg)
  require("gears").debug.print_warning("vimado: osk: " .. msg)
end

local function stop()
  if pid then require("awful").spawn({ "kill", tostring(pid) }, false) end
  pid, shown = nil, false
end

local function launch()
  local oskcmd = require("vimado.oskcmd")
  local argv = oskcmd.argv(cfg(), require("vimado.config").theme, { font = require("vimado.palette").fonts.mono })
  local spawn = require("vimado.spawn")
  local p = spawn.run(argv)
  if type(p) ~= "number" then return false end
  pid, shown = p, true
  spawn.on_exit(p, function() if pid == p then pid, shown = nil, false end end)
  return true
end

function M.show()
  local oskcmd = require("vimado.oskcmd")
  if not M.enabled() then return false end
  if not pid then return launch() end  -- a fresh process comes up visible
  local step = oskcmd.step(oskcmd.kind(oskcmd.cmd(cfg())), "show")
  if step and step.signal then
    require("awful").spawn(oskcmd.kill_argv(step, pid), false)
  elseif step and step.argv then
    require("awful").spawn.easy_async(step.argv, function(_, _, _, code)
      if code ~= 0 then stop(); launch() end  -- no D-Bus name: start it again
    end)
  else
    return false
  end
  shown = true
  return true
end

function M.hide()
  local oskcmd = require("vimado.oskcmd")
  if not M.enabled() or not pid then shown = false; return false end
  local step = oskcmd.step(oskcmd.kind(oskcmd.cmd(cfg())), "hide")
  if step and step.signal then
    require("awful").spawn(oskcmd.kill_argv(step, pid), false)
  elseif step and step.argv then
    require("awful").spawn.easy_async(step.argv, function(_, _, _, code)
      if code ~= 0 then stop() end
    end)
  else
    stop()
  end
  shown = false
  return true
end

function M.toggle()
  if shown then return M.hide() end
  return M.show()
end

-- Onboard: install the generated theme into its user dir and point org.onboard
-- at it. Like gtksync's gsettings, a nested vimado leaves the user's dconf alone.
function M.start(theme_id)
  local oskcmd, onboard = require("vimado.oskcmd"), require("vimado.onboard")
  local argv = oskcmd.cmd(cfg())
  if not argv then return end
  awesome.connect_signal("exit", stop)
  if oskcmd.kind(argv) ~= "onboard" then return end
  if not require("vimado.gtk").enabled(os.getenv) then return end
  local gears = require("gears")
  local data = os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")
  local dir = data .. "/onboard/themes"
  gears.filesystem.make_directories(dir)
  for file, text in pairs(onboard.files(theme_id)) do
    local f = io.open(dir .. "/" .. file)
    local old = f and f:read("a")
    if f then f:close() end
    if onboard.ours(old) then
      local ok, err = require("vimado.kitty").write_atomic(dir .. "/" .. file, text)
      if not ok then warn(tostring(err)) end
    else
      warn(file .. " is not vimado's (no marker line): kept")
    end
  end
  if os.getenv("VIMADO_SESSION") == "0" and os.getenv("VIMADO_GSETTINGS") ~= "1" then return end
  for _, a in ipairs(onboard.gsettings(theme_id, dir)) do require("awful").spawn(a, false) end
end

return M
