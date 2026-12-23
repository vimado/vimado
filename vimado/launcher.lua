-- vimado/launcher.lua — mod+r, the bar button and the desk menu's launcher: the
-- installed apps (vimado/appscan.lua) in the palette's pick list (#248), drawn
-- by vimado itself in both skins. vimado spawns the pick, so it knows the pid for
-- the insert keys' placement. config.launcher_cmd (e.g. rofi) replaces it.
local config = require("vimado.config")
local T = require("vimado.skin").t
local palette = require("vimado.palette")
local skin = require("vimado.skin")
local apps = require("vimado.apps")
local appscan = require("vimado.appscan")
local menus = require("vimado.menus")

local L = {}

-- opts (optional, for the insert keys, #192): on_spawn(pid, snid) once the
-- pick is spawned; for a launcher_cmd (vimado doesn't start the app)
-- on_spawn(nil, nil, launcher_pid), so its own window isn't claimed;
-- on_cancel() when nothing was launched (Escape, a failed spawn);
-- on_window(c, copy): the windows show below the apps (#282) and a picked
-- one comes here instead, copy true for Shift+Enter.
function L.open(opts)
  opts = opts or {}
  if config.launcher_cmd then
    local pid = require("vimado.spawn").spawn(config.launcher_cmd, true)
    if opts.on_spawn then opts.on_spawn(nil, nil, type(pid) == "number" and pid or nil) end
    return
  end
  local cmdpalette = require("vimado.cmdpalette")
  -- the scanned apps, else the built-in list: before the startup scan lands,
  -- or when it found nothing (no readable XDG dirs), mod+r still opens at once
  local function rows()
    local scanned = apps.rows(appscan.get(), skin.traits[palette.skin].app_hint, appscan.counts())
    return #scanned > 0 and scanned or menus.app_rows(config)
  end
  cmdpalette.open{
    rows = rows(), source = "launcher",
    title = T("menu_apps"), placeholder = T("launcher_ph"), key = "mod+r", note = T("launcher_note"),
    windows = opts.on_window ~= nil,
    unmatched = config.palette.launcher_run,
    on_pick = function(row, query, alt)
      -- text that matched nothing (palette.launcher_run, #709): by `sh -c`
      if not row then
        local pid, snid = require("vimado.exrun").launch(require("vimado.excmd").launcher_line(query))
        if type(pid) ~= "number" then
          if opts.on_cancel then opts.on_cancel() end
        elseif opts.on_spawn then
          opts.on_spawn(pid, snid)
        end
        return
      end
      if row.op and row.op.kind == "place" then
        if row.op.client.valid then opts.on_window(row.op.client, alt)
        elseif opts.on_cancel then opts.on_cancel() end
        return
      end
      -- Shift+Enter: the launcher card's "runs in a terminal"
      local cmd = apps.command(row, alt, config.terminal)
      local pid, snid
      if row.app then pid, snid = appscan.launch(row.app, cmd) else pid, snid = require("vimado.spawn").spawn(cmd) end
      if type(pid) ~= "number" then
        require("vimado.spawn").failed(pid)
        if opts.on_cancel then opts.on_cancel() end
        return
      end
      if opts.on_spawn then opts.on_spawn(pid, snid) end
    end,
    on_cancel = opts.on_cancel,
  }
  -- a scan that changed the list swaps in while this list is still up
  local mine = cmdpalette.opened
  appscan.refresh(function(changed)
    if changed and cmdpalette.opened == mine then cmdpalette.set_rows(rows()) end
  end)
end

return L
