-- vimado/barfocus.lua — tells each bar whether its screen is the focused one (#519).
-- Runtime; vimado/screenfocus.lua decides. A bar watches its screen and is called
-- with "focus" | "other" | nil, once per change of its own state: focus moving
-- between clients of one screen repaints nothing. The checks run in a delayed
-- call, so unfocus + focus of a move settle into one pass.
local awful = require("awful")
local gears = require("gears")
local config = require("vimado.config")
local screenfocus = require("vimado.screenfocus")

local B = {}

local watchers = {} -- screen -> { fn = true }
local last = {}     -- screen -> last state told
local connected, queued = false, false

local function compute()
  if not config.wibar.focus_edge then return {} end
  local list = {}
  for s in screen do list[#list + 1] = s end
  local cs = client.focus and client.focus.screen
  return screenfocus.states(list, screenfocus.focused(cs, awful.screen.focused()))
end

local function check()
  queued = false
  local now = compute()
  for s, subs in pairs(watchers) do
    if s.valid and now[s] ~= last[s] then
      last[s] = now[s]
      for fn in pairs(subs) do fn(now[s]) end
    end
  end
end

local function queue()
  if queued then return end
  queued = true
  gears.timer.delayed_call(check)
end

local function connect()
  if connected then return end
  connected = true
  client.connect_signal("focus", queue)
  client.connect_signal("unfocus", queue)
  screen.connect_signal("added", queue)
  screen.connect_signal("removed", queue)
end

-- fn(state) now and on each change; returns the undo for the screen's "removed"
function B.watch(s, fn)
  connect()
  watchers[s] = watchers[s] or {}
  watchers[s][fn] = true
  last[s] = compute()[s]
  fn(last[s])
  return function()
    if watchers[s] then
      watchers[s][fn] = nil
      if next(watchers[s]) == nil then watchers[s], last[s] = nil, nil end
    end
  end
end

return B
