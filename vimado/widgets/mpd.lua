-- vimado/widgets/mpd.lua — now-playing poller (mpc, playerctl fallback).
-- watch(cb) calls cb{ track, playing, pct } every 5s; toggle() play/pauses.
-- playerctl gives no cheap progress, so pct stays 0 on that path.
local awful = require("awful")
local gears = require("gears")
local parse = require("vimado.widgets.parse")

local M = {}
local watchers = {}

local function poll(cb)
  awful.spawn.easy_async_with_shell("mpc status 2>/dev/null", function(out)
    local m = parse.mpc_status(out or "")
    if m then return cb(m) end
    awful.spawn.easy_async_with_shell(
      "playerctl metadata --format '{{artist}} - {{title}}' 2>/dev/null && playerctl status 2>/dev/null",
      function(o)
        local track, st = (o or ""):match("^([^\n]+)\n(%a+)")
        cb{ track = track or "—", playing = st == "Playing", pct = 0 }
      end)
  end)
end

local function refresh() for _, cb in ipairs(watchers) do poll(cb) end end

function M.watch(cb)
  watchers[#watchers + 1] = cb
  poll(cb)
  if #watchers == 1 then gears.timer{ timeout = 5, autostart = true, callback = refresh } end
end

function M.toggle()
  awful.spawn.easy_async_with_shell(
    "mpc -q toggle 2>/dev/null || playerctl play-pause 2>/dev/null", refresh)
end

return M
