-- optional: `luarocks install luacheck` then `luacheck manga rc.lua`
std = "lua53"
max_line_length = false
globals = { "awesome", "screen", "client", "mouse", "root", "tag", "mousegrabber" }
ignore = { "212", "431", "631" }
exclude_files = { "fonts/", "rofi/", "docs/", "spec/" }
