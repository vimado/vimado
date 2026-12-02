-- vimado/launcher.lua — mod+r, the bar button and the desk menu's launcher: the
-- installed apps (vimado/appscan.lua) in the palette's pick list (#248), drawn
-- by vimado itself in both skins. vimado spawns the pick, so it knows the pid for
-- the insert keys' placement. config.launcher_cmd (e.g. rofi) replaces it.
local awful = require("awful")
local config = require("vimado.config")
local palette = require("vimado.palette")
local skin = require("vimado.skin")
local apps = require("vimado.apps")
local appscan = require("vimado.appscan")

local L = {}

-- opts (optional, for the insert keys, #192): on_spawn(pid, snid) once the
-- pick is spawned, with no arguments for a launcher_cmd (vimado doesn't start
-- the app); on_cancel() when nothing was launched (Escape, a failed spawn).
function L.open(opts)
  opts = opts or {}
  if config.launcher_cmd then
    awful.spawn.with_shell(config.launcher_cmd)
    if opts.on_spawn then opts.on_spawn() end
    return
  end
  -- the first open can beat the startup scan: open once it lands
  if #appscan.get() == 0 then
    appscan.refresh(function() if #appscan.get() > 0 then L.open(opts) end end)
    return
  end
  -- installs since the last scan show from the next open on
  appscan.refresh()
  require("vimado.cmdpalette").open{
    rows = apps.rows(appscan.get(), skin.traits[palette.skin].app_hint),
    counts = appscan.counts(),
    title = "applications", placeholder = "run a program", key = "mod+r", note = "shift+enter in a terminal",
    on_pick = function(row, _, alt)
      -- Shift+Enter: the launcher card's "runs in a terminal"
      local cmd = alt and (config.terminal .. " -e " .. row.arg) or row.arg
      local pid, snid = awful.spawn(cmd)
      if type(pid) ~= "number" then
        if opts.on_cancel then opts.on_cancel() end
        return
      end
      appscan.launched(row.app.name)
      if opts.on_spawn then opts.on_spawn(pid, snid) end
    end,
    on_cancel = opts.on_cancel,
  }
end

return L
