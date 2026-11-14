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

function L.open()
  detect(function(ok)
    if ok then
      -- built per open so the theme and the active tag's ink are current
      awful.spawn.with_shell(config.launcher_cmd
        or rofi.command(config.root, palette.role, ink.current(), config.terminal, palette.skin,
          palette.metrics.dpi))
    else
      native_menu():toggle()
    end
  end)
end

return L
