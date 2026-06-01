-- vimado/launcher.lua — rofi launcher with a native awful.menu fallback.
local awful = require("awful")
local config = require("vimado.config")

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
  return awful.menu({
    theme = { width = 220 },
    items = {
      { "jupyter", "jupyter-lab" },
      { "kitty",   config.terminal },
      { "firefox", "firefox" },
      { "btop",    config.terminal .. " -e btop" },
      { "neovim",  config.terminal .. " -e " .. config.editor },
      { "ncmpcpp", config.terminal .. " -e ncmpcpp" },
      { "power",   {
        { "lock",     "loginctl lock-session" },
        { "reboot",   "systemctl reboot" },
        { "shutdown", "systemctl poweroff" },
      } },
    },
  })
end

function L.open()
  detect(function(ok)
    if ok then
      awful.spawn.with_shell(config.launcher_cmd)
    else
      native_menu():toggle()
    end
  end)
end

return L
