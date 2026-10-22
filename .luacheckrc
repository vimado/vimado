-- optional: `luarocks install luacheck` then `make lint`
std = "lua53"
max_line_length = false
globals = { "awesome", "screen", "client", "mouse", "root", "tag", "mousegrabber" }
ignore = { "212", "431", "631" }
-- vimado/ai/ is generated from src/vimado/ai/*.fnl, vimado/vendor/ is third-party
exclude_files = { "fonts/", "rofi/", "docs/", "spec/", "src/", "vimado/ai/", "vimado/vendor/" }
