-- vimado/screensaver.lua — vimado owns org.freedesktop.ScreenSaver (#146, ADR
-- 0019): while a caller holds an Inhibit cookie (Chromium and Electron only
-- ask over D-Bus) the X screensaver (the idle lock xss-lock follows) and DPMS
-- are off and vimado/autosuspend.lua holds; the last UnInhibit, or the last
-- caller vanishing, restores power.idle / power.blank. Also applies those two
-- at startup (#85, #141). Cookies survive mod+ctrl+r via vimado/inhibit.lua.
-- On somewm (#403) a swayidle child runs the timeouts and an inhibit sets
-- awesome.idle_inhibit, which holds swayidle's timeouts too.
-- Runtime module: nothing built at require time.
local awful = require("awful")
local gears = require("gears")
local compat = require("vimado.compat")
local config = require("vimado.config")
local inhibit = require("vimado.inhibit")

local M = {}

M.NAME = "org.freedesktop.ScreenSaver"
-- the spec's path, plus the short one older callers (xdg-screensaver) use
M.PATHS = { "/org/freedesktop/ScreenSaver", "/ScreenSaver" }

local XML = [[<node><interface name="org.freedesktop.ScreenSaver">
<method name="Inhibit"><arg name="application_name" type="s" direction="in"/>
<arg name="reason_for_inhibit" type="s" direction="in"/><arg name="cookie" type="u" direction="out"/></method>
<method name="UnInhibit"><arg name="cookie" type="u" direction="in"/></method>
<method name="SimulateUserActivity"/>
</interface></node>]]

local st, started
-- what serve() registered on the bus, released on "exit" (#426): somewm's
-- hot reload closes the Lua state and a callback left behind crashes it
local held
-- somewm: the swayidle this Lua state spawned, killed on "exit" (a reload
-- spawns its own, with the reloaded knobs)
local swayidle

local function warn(msg) gears.debug.print_warning("vimado.screensaver: " .. msg) end

-- this awesome's pid (as vimado/liner.lua): restart execs in place and keeps it
local function own_pid()
  local f = io.open("/proc/self/stat", "r")
  if not f then return nil end
  local stat = f:read("l") or ""
  f:close()
  return tonumber(stat:match("^(%d+)"))
end

local function state_path() return inhibit.path(os.getenv("XDG_RUNTIME_DIR"), os.getenv("DISPLAY")) end

-- somewm: swayidle once per Lua state; logind's events only where the
-- session may act (the nested harness shares the host's system bus)
local function spawn_swayidle()
  local idle = require("vimado.idle")
  local argv = idle.swayidle_argv({
    idle = config.power.idle, blank = config.power.blank,
    lock = table.concat(require("vimado.lock").argv(config.theme), " "),
    logind = idle.may_act(os.getenv),
  })
  if not argv then return end
  local pid = awful.spawn(argv, false)
  if type(pid) ~= "number" then
    warn("can't run swayidle; power.idle / power.blank not applied: " .. tostring(pid))
    return
  end
  swayidle = pid
end

function M.swayidle_pid() return swayidle end

-- the X side: paused while inhibited, else the configured timeouts. DPMS
-- only where the server has it (xset exits 0 either way, #141).
local function apply(startup)
  local paused = M.active()
  if compat.somewm then
    awesome.idle_inhibit = paused
    if startup then spawn_swayidle() end
    return
  end
  awful.spawn(paused and { "xset", "s", "off" } or require("vimado.lock").idle_argv(config.power.idle), false)
  awful.spawn.easy_async({ "xset", "q" }, function(out)
    local idle = require("vimado.idle")
    if idle.has_dpms(out) then
      awful.spawn(paused and { "xset", "-dpms" } or idle.dpms_argv(config.power.blank), false)
    elseif startup then
      warn("no DPMS on this X server; power.blank not applied")
    end
  end)
end

local function changed(flip, what)
  if flip then apply(false) end
  io.stderr:write(("vimado: screensaver: %s (%d held)\n"):format(what, #inhibit.list(st)))
end

local function method_call(_, sender, _, _, method, params, inv)
  local GLib = require("lgi").GLib
  if method == "Inhibit" then
    local cookie, flip = inhibit.add(st, sender, params[1], params[2])
    inv:return_value(GLib.Variant("(u)", { cookie }))
    changed(flip, ("inhibit %d by %s (%s: %s)"):format(cookie, sender, params[1], params[2]))
  elseif method == "UnInhibit" then
    local flip = inhibit.remove(st, params[1])
    inv:return_value(nil)
    changed(flip, ("uninhibit %d by %s"):format(params[1], sender))
  elseif method == "SimulateUserActivity" then
    inv:return_value(nil)
    if not compat.somewm then
      awful.spawn({ "xset", "s", "reset" }, false)
    elseif not awesome.idle_inhibit then
      -- somewm has no reset: an inhibit restarts the idle timers
      awesome.idle_inhibit = true
      awesome.idle_inhibit = false
    end
  end
end

local function name_has_owner(bus, name)
  local lgi = require("lgi")
  local Gio, GLib = lgi.Gio, lgi.GLib
  local ok, r = pcall(bus.call_sync, bus, "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
    "NameHasOwner", GLib.Variant("(s)", { name }), GLib.VariantType("(b)"), Gio.DBusCallFlags.NONE, -1)
  return ok and r and r[1]
end

-- the cookies the awesome before mod+ctrl+r held, minus callers gone meanwhile
-- (unique names are never reused on a bus); read once, then deleted
local function restore(bus)
  local path = state_path()
  local f = path and io.open(path, "r")
  if not f then return inhibit.new() end
  local text = f:read("a")
  f:close()
  os.remove(path)
  local s, err = inhibit.decode(text, own_pid())
  if not s then
    warn("ignoring " .. path .. ": " .. tostring(err))
    return inhibit.new()
  end
  for _, h in ipairs(inhibit.list(s)) do
    if not (bus and name_has_owner(bus, h.sender)) then inhibit.drop_sender(s, h.sender) end
  end
  return s
end

local function save()
  local path = state_path()
  if not path or not M.active() then return end
  gears.filesystem.make_directories(path:match("^(.*)/"))
  local Gio = require("lgi").Gio
  local ok, err = pcall(function()
    assert(Gio.File.new_for_path(path):replace_contents(inhibit.encode(st, own_pid()), nil, false,
      Gio.FileCreateFlags.PRIVATE, nil))
  end)
  if not ok then warn("can't keep the inhibitors across the restart: " .. tostring(err)) end
end

-- the bus, or nil (no session bus: warned, the timeouts still apply)
local function serve()
  local lgi = require("lgi")
  local Gio, GObject = lgi.Gio, lgi.GObject
  local ok, bus = pcall(Gio.bus_get_sync, Gio.BusType.SESSION)
  if not ok or not bus then
    warn("no session bus; " .. M.NAME .. " not served: " .. tostring(bus))
    return nil
  end
  local info = Gio.DBusNodeInfo.new_for_xml(XML).interfaces[1]
  held = { bus = bus, objects = {} }
  for _, p in ipairs(M.PATHS) do
    local id = bus:register_object(p, info, GObject.Closure(method_call))
    if not id or id == 0 then
      warn("can't register " .. p)
      return nil
    end
    table.insert(held.objects, id)
  end
  held.subscription = bus:signal_subscribe("org.freedesktop.DBus", "org.freedesktop.DBus", "NameOwnerChanged",
    "/org/freedesktop/DBus", nil, Gio.DBusSignalFlags.NONE, function(_, _, _, _, _, p)
      local name, new = p[1], p[3]
      if new ~= "" or not inhibit.watches(st, name) then return end
      local n, flip = inhibit.drop_sender(st, name)
      changed(flip, ("dropped %d cookie(s) of vanished %s"):format(n, name))
    end)
  -- no queueing and no replace: another owner (a desktop's power manager) wins
  held.owner = Gio.bus_own_name_on_connection(bus, M.NAME, Gio.BusNameOwnerFlags.DO_NOT_QUEUE, nil,
    GObject.Closure(function() warn(M.NAME .. " is owned by another program; vimado doesn't inhibit") end))
  return bus
end

-- each release pcalled: "exit" must not throw; the shared bus is dropped,
-- never closed (somewm's naughty/dbus.lua)
local function release()
  if not held then return end
  local Gio = require("lgi").Gio
  if held.owner then pcall(Gio.bus_unown_name, held.owner) end
  if held.subscription then pcall(held.bus.signal_unsubscribe, held.bus, held.subscription) end
  for _, id in ipairs(held.objects) do pcall(held.bus.unregister_object, held.bus, id) end
  held = nil
end

function M.active() return st ~= nil and inhibit.active(st) end

-- idempotent: a restart re-runs it in a fresh Lua state
function M.start()
  if started then return end
  started = true
  local bus = inhibit.may_own(os.getenv) and serve() or nil
  st = restore(bus)
  apply(true)
  awesome.connect_signal("exit", function(restarting)
    if restarting then save() end
    release()
    if swayidle then
      pcall(awesome.kill, swayidle, 15)
      swayidle = nil
    end
  end)
end

return M
