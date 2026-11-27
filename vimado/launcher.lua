-- vimado/launcher.lua — rofi launcher with a native awful.menu fallback.
local awful = require("awful")
local config = require("vimado.config")
local menus = require("vimado.menus")
local ink = require("vimado.ink")
local palette = require("vimado.palette")
local rofi = require("vimado.rofi")

local L = {}
local has_rofi = nil

local function detect(cb)
  if has_rofi ~= nil then cb(has_rofi); return end
  awful.spawn.easy_async_with_shell("command -v rofi", function(out)
    has_rofi = (out ~= nil and out:match("%S") ~= nil)
    cb(has_rofi)
  end)
end

local function native_menu()
  local items = {}
  for _, a in ipairs(menus.apps(config)) do items[#items + 1] = { a.name, a.cmd } end
  -- power commands are shell lines (docs/CUSTOMIZING.md); a string item would awful.spawn them
  local function sh(cmd) return function() awful.spawn.with_shell(cmd) end end
  local lock = require("vimado.lock").command(config.power.lock, os.getenv("XDG_SESSION_ID"), config.theme)
  items[#items + 1] = { "power", {
    { "lock",     sh(lock) },
    { "suspend",  sh(config.power.suspend) },
    { "reboot",   sh(config.power.reboot) },
    { "shutdown", sh(config.power.shutdown) },
  } }
  return awful.menu({ theme = { width = palette.px(220) }, items = items })
end

-- on_exit (optional), for the insert keys (#192): called once, with
-- ("exit", ok) when the built-in rofi command ends (ok: it ran something,
-- exit 0; Escape exits 1), or ("untracked") when there is no process to
-- watch: a custom launcher_cmd or the native menu.
function L.open(on_exit)
  detect(function(ok)
    if ok then
      -- built per open so the theme and the active tag's ink are current
      local cmd = config.launcher_cmd
        or rofi.command(config.root, palette.role, ink.current(), config.terminal, palette.skin,
          palette.metrics.dpi)
      if not on_exit or config.launcher_cmd then
        awful.spawn.with_shell(cmd)
        if on_exit then on_exit("untracked") end
        return
      end
      -- awesome reaps its children itself, so a GLib child watch sees -1; the
      -- exit callback has the real code. easy_async would wait for the pipes
      -- the launched app inherits (for the app to quit): drain them instead
      local function drain() end
      awful.spawn.with_line_callback({ "sh", "-c", cmd }, {
        stdout = drain, stderr = drain,
        exit = function(reason, code) on_exit("exit", reason == "exit" and code == 0) end,
      })
    else
      native_menu():toggle()
      if on_exit then on_exit("untracked") end
    end
  end)
end

return L
