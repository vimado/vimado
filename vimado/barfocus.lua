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

local poll -- the pointer poll, started only while screenfocus.polls

local function screens()
  local list = {}
  for s in screen do list[#list + 1] = s end
  return list
end

local function sync_poll()
  if not poll then return end
  local want = screenfocus.polls(config.wibar.focus_edge, #screens(), client.focus ~= nil)
  if want and not poll.started then poll:start() elseif not want and poll.started then poll:stop() end
end

local function compute()
  if not config.wibar.focus_edge then return {} end
  local list = screens()
  local cs = client.focus and client.focus.screen
  return screenfocus.states(list, screenfocus.focused(cs, awful.screen.focused()))
end

local function check()
  queued = false
  sync_poll()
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
  -- no client focused: the mouse's screen holds the keys, and a tag switch or a
  -- mode starting is when `gt` / the pointer landed there (the bars' mouse::enter
  -- are wired through B.queue)
  tag.connect_signal("property::selected", queue)
  awesome.connect_signal("vimado::modal", queue)
  -- awesome has no signal for the pointer crossing to a screen without a bar hit (empty
  -- desktop): poll while sync_poll says so; check() repaints on a real change only
  poll = gears.timer{ timeout = 0.3, callback = function() queue(); return true end }
end

-- a wibox calls this on mouse::enter: the pointer may have crossed to another screen
B.queue = queue

-- fn(state) now and on each change; returns the undo for the screen's "removed"
function B.watch(s, fn)
  connect()
  watchers[s] = watchers[s] or {}
  watchers[s][fn] = true
  last[s] = compute()[s]
  fn(last[s])
  queue() -- settles the poll for the screens as they are now
  return function()
    if watchers[s] then
      watchers[s][fn] = nil
      if next(watchers[s]) == nil then watchers[s], last[s] = nil, nil end
    end
  end
end

return B
