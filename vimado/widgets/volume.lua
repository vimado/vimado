-- vimado/widgets/volume.lua — pamixer/amixer volume cell with scroll + mute.
-- cell(horizontal) -> widget, control (sysmon.control), watcher. change(action) ("up" | "down" | "mute")
-- is the one path for the media keys, the cell's buttons and the OSD (#83):
-- it re-reads every live cell once the change has landed, then calls done().
local awful = require("awful")
local gears = require("gears")
local media = require("vimado.media")
local sysmon = require("vimado.widgets.sysmon")
local watchers = require("vimado.widgets.watchers")

local M = {}
-- s: the timer and what vimado_widgets_state reports. vimado's own changes
-- (keys, buttons, OSD) re-read at once; this only catches other mixers, so
-- it can be slow (#526; a pactl subscribe process would cost more idle than it saves)
local INTERVAL = 15

-- control -> update for each cell; the gutter rebuilds its cells and stops
-- the old ones (dead), and pauses them while it is hidden
local cells = setmetatable({}, { __mode = "k" })

local function refresh()
  for c, update in pairs(cells) do
    if c.dead then cells[c] = nil elseif not c.paused then update() end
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
  local w, cell = sysmon.cell("vol", horizontal)
  local h = watchers.add{ name = "vol", bar = "sidebar", command = media.VOLUME_GET, interval = INTERVAL }

  local function update()
    awful.spawn.easy_async_with_shell(media.VOLUME_GET, function(out, err, reason, code)
      h:report(out, err, reason, code)
      cell.show(out and out:match("%d+") or "--")
    end)
  end

  w:buttons(gears.table.join(
    awful.button({}, 4, function() M.change("up") end),
    awful.button({}, 5, function() M.change("down") end),
    awful.button({}, 1, function() M.change("mute") end)))

  update()
  local timer = gears.timer{ timeout = INTERVAL, autostart = true, callback = update }
  local c = sysmon.control(timer, function()
    update()
    if not timer.started then timer:start() end
  end)
  cells[c] = update
  return w, sysmon.foldable(c, cell, h, INTERVAL), h
end

return M
