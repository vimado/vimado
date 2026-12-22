-- vimado/reloader.lua — reload_on_save (#290): restart awesome when the user
-- config file, or a config-dir module it required (#648), is saved and the
-- config validates; a bad save toasts and keeps the session.
-- Watches directories, not the file: an editor's rename-on-save swaps the inode
-- a file monitor holds. Decisions live in vimado/reload.lua (pure).
local gears = require("gears")
local T = require("vimado.skin").t
local naughty = require("naughty")
local compat = require("vimado.compat")
local lgi = require("lgi")
local Gio, GLib = lgi.Gio, lgi.GLib
local config = require("vimado.config")
local settings = require("vimado.settings")
local reload = require("vimado.reload")

local M = {}

-- kept referenced: a collected GFileMonitor stops emitting; by_dir: dir -> monitor
local monitors, by_dir, timer, state, last
-- config.lua then its modules' files; watches: reload.watch_all of them
local paths, watches

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local body = f:read("a")
  f:close()
  return body
end

local function now() return GLib.get_monotonic_time() / 1e6 end

local watch

local function settle()
  local left = reload.wait(state, now())
  if not left then return end
  if left > 0 then
    timer.timeout = left
    timer:again()
    return
  end
  state = nil
  local snap = reload.snapshot(paths, read)
  local err, modules
  if snap then err, modules = settings.check_user(paths[1]) end
  local action = reload.decide(last, snap, err)
  if action == "restart" then
    awesome.restart()
  elseif action == "refuse" then
    -- a module the refused save newly required (maybe the broken one) is
    -- watched too, so fixing it retries; then this content has had its toast
    watch(paths[1], modules)
    last = reload.snapshot(paths, read)
    compat.notify{ preset = naughty.config.presets.critical,
      title = T("t_reload_refused"), text = err }
  end
end

-- the symlink's text, or nil (not a link, or no file yet)
local function link_target(path)
  local ok, info = pcall(function()
    return Gio.File.new_for_path(path):query_info("standard::is-symlink,standard::symlink-target",
      Gio.FileQueryInfoFlags.NOFOLLOW_SYMLINKS, nil)
  end)
  -- a plain file's info has no symlink-target: asking for it is a GLib critical
  if not (ok and info and info:get_is_symlink()) then return nil end
  return info:get_symlink_target()
end

local function changed(_, file, other, event)
  if reload.relevant(watches, file and file:get_path(), other and other:get_path(), event) then
    state = reload.poke(state, now())
    timer.timeout = reload.DEBOUNCE
    timer:again()
  end
end

-- watch `path` and `modules` (the files config.lua required), adding to what
-- is watched already: a directory monitor per new directory
function watch(path, modules)
  local files = { { path = path, target = link_target(path) } }
  local seen = { [path] = true }
  for _, p in ipairs(paths or {}) do
    if not seen[p] then seen[p] = true; files[#files + 1] = { path = p, target = link_target(p) } end
  end
  for _, p in ipairs(modules or {}) do
    if not seen[p] then seen[p] = true; files[#files + 1] = { path = p, target = link_target(p) } end
  end
  paths = {}
  for i, f in ipairs(files) do paths[i] = f.path end
  watches = reload.watch_all(files)
  for _, dir in ipairs(reload.dirs(watches)) do
    if not by_dir[dir] then
      local mon, err = Gio.File.new_for_path(dir):monitor_directory(Gio.FileMonitorFlags.WATCH_MOVES, nil)
      if mon then
        mon.on_changed = changed
        by_dir[dir] = mon
        monitors[#monitors + 1] = mon
      else
        gears.debug.print_warning(("vimado.reloader: can't watch %s: %s"):format(dir, tostring(err)))
      end
    end
  end
end

-- true when watching; idempotent (one set of monitors per awesome process)
function M.start()
  if monitors or not config.reload_on_save then return monitors ~= nil end
  timer = gears.timer{ timeout = reload.DEBOUNCE, single_shot = true, callback = settle }
  monitors, by_dir = {}, {}
  watch(settings.user_path(os.getenv), config.user_modules)
  last = reload.snapshot(paths, read)
  -- a monitor's GLib source outlives somewm's in-place reload (#426) unless
  -- the monitor is finalized: GLib destroys the source there, not on cancel
  awesome.connect_signal("exit", function()
    for _, mon in ipairs(monitors or {}) do mon:cancel() end
    monitors, by_dir = nil, nil
    collectgarbage()
  end)
  return #monitors > 0
end

return M
