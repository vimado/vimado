-- vimado/widgets/mpd.lua — now-playing poller (mpc, playerctl fallback).
-- watch(cb) calls cb{ track, playing, pct } every 5s (unwatch(cb) stops it);
-- toggle(), next(), prev() drive the player (vimado.media) and re-poll.
-- playerctl gives no cheap progress, so pct stays 0 on that path.
local awful = require("awful")
local gears = require("gears")
local parse = require("vimado.widgets.parse")
local media = require("vimado.media")
local registry = require("vimado.widgets.watchers")

local M = {}
local watchers = {}
local timer
-- one record for the module's poll (mpc, then playerctl), while anyone watches
local watcher
local INTERVAL = 5  -- s: the timer and what vimado_widgets_state reports
local PLAYERCTL = "playerctl metadata --format '{{artist}} - {{title}}' 2>/dev/null && playerctl status 2>/dev/null"

-- every aux bar (one per screen) polls; only the first one's runs count,
-- so runs and interval stay per tick
local function report(cb, ...)
  if watcher and cb == watchers[1] then watcher:report(...) end
end

local function poll(cb)
  awful.spawn.easy_async_with_shell("mpc status 2>/dev/null", function(out, err, reason, code)
    local m = parse.mpc_status(out or "")
    if m then
      report(cb, out, err, reason, code)
      return cb(m)
    end
    awful.spawn.easy_async_with_shell(PLAYERCTL,
      function(o, e, r, c)
        report(cb, o, e, r, c)
        local track, st = (o or ""):match("^([^\n]+)\n(%a+)")
        cb{ track = track or "—", playing = st == "Playing", pct = 0 }
      end)
  end)
end

local function refresh() for _, cb in ipairs(watchers) do poll(cb) end end

function M.watch(cb)
  watchers[#watchers + 1] = cb
  -- private: the output is the track (vimado_widgets_state withholds it)
  watcher = watcher or registry.add{ name = "player", bar = "sidebar", private = true,
    command = "mpc status || " .. PLAYERCTL, interval = INTERVAL }
  poll(cb)
  -- one timer for the module: watchers come and go when the aux bar rebuilds
  timer = timer or gears.timer{ timeout = INTERVAL, callback = refresh }
  if not timer.started then timer:start() end
end

function M.unwatch(cb)
  for i = #watchers, 1, -1 do
    if watchers[i] == cb then table.remove(watchers, i) end
  end
  -- no player in the rebuilt aux bar: don't keep spawning mpc every 5s
  if #watchers == 0 and timer and timer.started then timer:stop() end
  if #watchers == 0 and watcher then watcher:remove(); watcher = nil end
end

local function control(action)
  return function() awful.spawn.easy_async_with_shell(media.player(action), refresh) end
end
M.toggle, M.next, M.prev = control("toggle"), control("next"), control("prev")

return M
