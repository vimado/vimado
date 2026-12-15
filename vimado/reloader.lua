-- vimado/reloader.lua — reload_on_save (#290): restart awesome when the user
-- config file is saved and validates; a bad save toasts and keeps the session.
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

-- kept referenced: a collected GFileMonitor stops emitting
local monitors, timer, state, last

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local body = f:read("a")
  f:close()
  return body
end

local function now() return GLib.get_monotonic_time() / 1e6 end

local function settle(path)
  local left = reload.wait(state, now())
  if not left then return end
  if left > 0 then
    timer.timeout = left
    timer:again()
    return
  end
  state = nil
  local body = read(path)
  local err = body and settings.check_user(path)
  local action = reload.decide(last, body, err)
  if action == "restart" then
    awesome.restart()
  elseif action == "refuse" then
    -- this content has had its toast; only a further change speaks again
    last = body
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

-- true when watching; idempotent (one set of monitors per awesome process)
function M.start()
  if monitors or not config.reload_on_save then return monitors ~= nil end
  local path = settings.user_path(os.getenv)
  last = read(path)
  local watches = reload.watches(path, link_target(path))
  timer = gears.timer{ timeout = reload.DEBOUNCE, single_shot = true,
    callback = function() settle(path) end }
  monitors = {}
  for _, w in ipairs(watches) do
    local mon, err = Gio.File.new_for_path(w.dir):monitor_directory(Gio.FileMonitorFlags.WATCH_MOVES, nil)
    if mon then
      mon.on_changed = function(_, file, other, event)
        if reload.relevant(watches, file and file:get_path(), other and other:get_path(), event) then
          state = reload.poke(state, now())
          timer.timeout = reload.DEBOUNCE
          timer:again()
        end
      end
      monitors[#monitors + 1] = mon
    else
      gears.debug.print_warning(("vimado.reloader: can't watch %s: %s"):format(w.dir, tostring(err)))
    end
  end
  -- a monitor's GLib source outlives somewm's in-place reload (#426) unless
  -- the monitor is finalized: GLib destroys the source there, not on cancel
  awesome.connect_signal("exit", function()
    for _, mon in ipairs(monitors or {}) do mon:cancel() end
    monitors = nil
    collectgarbage()
  end)
  return #monitors > 0
end

return M
