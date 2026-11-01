-- vimado/widgets/volume.lua — pamixer/amixer volume cell with scroll + mute.
-- cell(horizontal) -> widget, timer, watcher. change(action) ("up" | "down" | "mute")
-- is the one path for the media keys, the cell's buttons and the OSD (#83):
-- it re-reads every live cell once the change has landed, then calls done().
local awful = require("awful")
local gears = require("gears")
local palette = require("vimado.palette")
local media = require("vimado.media")
local sysmon = require("vimado.widgets.sysmon")
local watchers = require("vimado.widgets.watchers")

local M = {}
local INTERVAL = 3  -- s: the timer and what vimado_widgets_state reports

-- timer -> update for each cell; the aux bar rebuilds its cells, and the
-- sidebar stops the old timers, so a stopped timer marks a dead cell
local cells = setmetatable({}, { __mode = "k" })

local function refresh()
  for timer, update in pairs(cells) do
    if timer.started then update() else cells[timer] = nil end
  end
end

-- re-read only once the change has landed (a plain spawn races the read
-- and shows the old value)
function M.change(action, done)
  awful.spawn.easy_async_with_shell(media.volume(action), function()
    refresh()
    if done then done() end
  end)
end

function M.cell(horizontal)
  local w, val = sysmon.cell("vol", horizontal)
  local h = watchers.add{ name = "vol", bar = "sidebar", command = media.VOLUME_GET, interval = INTERVAL }

  local function update()
    awful.spawn.easy_async_with_shell(media.VOLUME_GET, function(out, err, reason, code)
      h:report(out, err, reason, code)
      local v = out and out:match("%d+")
      val.markup = "<span foreground='"..palette.ink.."'>"..(v or "--").."</span>"
    end)
  end

  w:buttons(gears.table.join(
    awful.button({}, 4, function() M.change("up") end),
    awful.button({}, 5, function() M.change("down") end),
    awful.button({}, 1, function() M.change("mute") end)))

  update()
  local timer = gears.timer{ timeout = INTERVAL, autostart = true, callback = update }
  cells[timer] = update
  return w, timer, h
end

return M
