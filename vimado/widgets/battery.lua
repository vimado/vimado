-- vimado/widgets/battery.lua — the one battery poller (#84): reads the first
-- system battery in sysfs, toasts once per low / critical crossing and
-- emits vimado::battery for the cells (sidebar, nahui bar). Independent of
-- the bars, so a hidden gutter still warns. No battery, no poller: start()
-- returns false and no cell is built. No upower/acpi: the kernel files do.
local gears = require("gears")
local config = require("vimado.config")
local parse = require("vimado.widgets.parse")
local watchers = require("vimado.widgets.watchers")

local B = {}
B.ROOT = "/sys/class/power_supply"  -- specs and Xvfb runs point it at a fake
B.INTERVAL = 60

local dir, timer, last, level

local function slurp(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

-- the first supply of type Battery that powers the system (a mouse or
-- headset battery has scope Device), by name
local function find()
  local Gio = require("lgi").Gio
  local e = Gio.File.new_for_path(B.ROOT):enumerate_children("standard::name", "NONE")
  if not e then return nil end
  local names = {}
  for info in function() return e:next_file() end do names[#names + 1] = info:get_name() end
  e:close()
  table.sort(names)
  for _, n in ipairs(names) do
    local d = ("%s/%s/"):format(B.ROOT, n)
    if (slurp(d .. "type") or ""):match("^Battery") and not (slurp(d .. "scope") or ""):match("^Device") then
      return d
    end
  end
end

local idle = require("vimado.idle")
-- survives a mod+ctrl+r restart, so a restart while still critical doesn't
-- run the action a second time (after resume); cleared once off critical
local ACTED = idle.state_path(os.getenv, "battery-acted")

-- the critical action's command, or nil: none set, or a nested/capture vimado,
-- which reads the host's real battery but must never suspend the host
local function action_command()
  if not idle.may_act(os.getenv) then return nil end
  return idle.critical_command(config.power.critical_action, config.power)
end

local function toast(b, will_act)
  local naughty = require("naughty")
  local compat = require("vimado.compat")
  local palette = require("vimado.palette")
  local text = require("vimado.skin").text
  local critical = b.level == "critical"
  local body = text(palette.skin, critical and "battery_critical" or "battery_low"):format(b.pct)
  if critical and will_act then
    local verb = text(palette.skin, "verb_" .. config.power.critical_action)
    body = body .. " " .. text(palette.skin, "battery_action"):format(verb)
  end
  compat.notify{
    preset = critical and naughty.config.presets.critical or naughty.config.presets.normal,
    appname = "battery", title = text(palette.skin, "battery"), text = body,
  }
end

-- `act`: false on B.poll(), which must not run a pending action early
local watcher, pending
local function tick(act)
  local cap, status = slurp(dir .. "capacity"), slurp(dir .. "status")
  local b = parse.battery(cap, status, config.battery.low, config.battery.critical)
  watcher:report(((cap or "") .. " " .. (status or "")):gsub("%s+", " "), not b and "no reading" or nil)
  if not b then return end
  local alert = parse.battery_alert(level, b.level)
  local cmd = action_command()
  local acted = idle.read_state(ACTED) ~= nil
  if b.level ~= "critical" and acted then idle.write_state(ACTED, nil); acted = false end
  -- the critical action (#141): armed at the crossing, run one poll later
  local step = act ~= false and parse.battery_act(pending, alert, b.level, acted) or nil
  if alert then toast(b, cmd ~= nil and step == "arm") end
  if step == "arm" and cmd then pending = true
  elseif step == "cancel" then pending = nil
  elseif step == "run" then
    pending = nil
    if cmd then
      idle.write_state(ACTED, config.power.critical_action)
      require("awful").spawn.with_shell(cmd)
    end
  end
  level = parse.battery_armed(level, b.level, (status or ""):match("^%s*Discharging") ~= nil)
  last = b
  awesome.emit_signal("vimado::battery", b)
end

-- the last reading ({ pct, charging, level }) or nil
function B.state() return last end

-- true when a battery exists (the poller runs); idempotent
function B.start()
  if timer then return true end
  dir = find()
  if not dir then return false end
  -- read in-process, so there is no command: say what is read
  watcher = watchers.add{ name = "battery", bar = "session",
    command = ("read %scapacity %sstatus"):format(dir, dir), interval = B.INTERVAL }
  timer = gears.timer{ timeout = B.INTERVAL, autostart = true, call_now = true, callback = tick }
  return true
end

-- re-read now (specs, and after a config reload)
function B.poll() if timer then tick(false) end end

return B
