-- rc.lua — vimado standalone rice (AwesomeWM v4.3).
-- Customize in ~/.config/vimado/config.lua or pass opts here; see docs/CUSTOMIZING.md.
pcall(require, "luarocks.loader")

-- LuaJIT's package.path has no ./?/init.lua (5.3's does), so require("vimado") fails; prepend
-- this checkout's ?.lua and ?/init.lua, once (#453).
do
  local dir = (debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$")) or "."
  local pat = dir .. "/?.lua;" .. dir .. "/?/init.lua;"
  if not package.path:find(pat, 1, true) then package.path = pat .. package.path end
end

require("vimado").setup()
