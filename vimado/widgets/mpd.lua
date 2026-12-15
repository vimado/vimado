-- vimado/widgets/mpd.lua — now-playing poller (mpc, playerctl fallback).
-- watch(cb) calls cb{ track, playing, pct } every 5s (15s with nothing playing) (unwatch(cb) stops it);
-- toggle(), next(), prev() drive the player (vimado.media) and re-poll.
-- playerctl gives no cheap progress, so pct stays 0 on that path.
local awful = require("awful")
local gears = require("gears")
local parse = require("vimado.widgets.parse")
local media = require("vimado.media")
local luacompat = require("vimado.luacompat")
local registry = require("vimado.widgets.watchers")

local M = {}
local watchers = {}
local timer
-- one record for the module's poll (mpc, then playerctl), while anyone watches
local watcher
local INTERVAL = 5  -- s: the timer while playing, and what vimado_widgets_state reports
local IDLE_INTERVAL = 15  -- s: nothing playing
local PLAYERCTL = "playerctl metadata --format '{{artist}} - {{title}}' 2>/dev/null && playerctl status 2>/dev/null"

-- one poll serves every gutter (one per screen): a spawn per watcher doubled
-- the cost for the same answer. A watcher joining mid-interval gets the last
-- result at once instead of a spawn of its own.
local last
local inflight = false
-- a poll asked for while one runs (toggle / next / prev): the running one may
-- return the old state, so it polls once more when done
local again = false

-- seconds to the next poll: progress only moves while playing; a stopped or
-- absent player (mpc and playerctl both spawned per poll) can wait (#526)
local function interval_for(m)
  return (m and m.playing) and INTERVAL or IDLE_INTERVAL
end

local function deliver(m)
  last = m
  local n = interval_for(m)
  if timer and timer.timeout ~= n then
    timer.timeout = n
    if timer.started then timer:again() end
    if watcher then watcher:set("interval", n) end
  end
  for _, cb in ipairs({ luacompat.unpack(watchers) }) do cb(m) end
end

local poll
function poll()
  if inflight then again = true; return end
  inflight = true
  local function done()
    inflight = false
    if again then again = false; poll() end
  end
  awful.spawn.easy_async_with_shell("mpc status 2>/dev/null", function(out, err, reason, code)
    local m = parse.mpc_status(out or "")
    if m then
      if watcher then watcher:report(out, err, reason, code) end
      deliver(m)
      return done()
    end
    awful.spawn.easy_async_with_shell(PLAYERCTL, function(o, e, r, c)
      if watcher then watcher:report(o, e, r, c) end
      local track, st = (o or ""):match("^([^\n]+)\n(%a+)")
      deliver{ track = track or "—", playing = st == "Playing", pct = 0 }
      done()
    end)
  end)
end

local function refresh() poll() end

function M.watch(cb)
  watchers[#watchers + 1] = cb
  -- private: the output is the track (vimado_widgets_state withholds it)
  watcher = watcher or registry.add{ name = "player", bar = "sidebar", private = true,
    command = "mpc status || " .. PLAYERCTL, interval = INTERVAL }
  if last then cb(last) else poll() end
  -- one timer for the module: watchers come and go when the gutter rebuilds
  timer = timer or gears.timer{ timeout = INTERVAL, callback = refresh }
  if not timer.started then timer:start() end
end

function M.unwatch(cb)
  for i = #watchers, 1, -1 do
    if watchers[i] == cb then table.remove(watchers, i) end
  end
  -- no player in the rebuilt gutter: don't keep spawning mpc every 5s
  if #watchers == 0 and timer and timer.started then timer:stop() end
  if #watchers == 0 and watcher then watcher:remove(); watcher = nil; last = nil end
end

local function control(action)
  return function() awful.spawn.easy_async_with_shell(media.player(action), refresh) end
end
M.toggle, M.next, M.prev = control("toggle"), control("next"), control("prev")

return M
