-- rc.lua — vimado standalone rice (AwesomeWM v4.3).
-- Customize in ~/.config/vimado/config.lua or pass opts here; see docs/CUSTOMIZING.md.
pcall(require, "luarocks.loader")

require("vimado").setup()
