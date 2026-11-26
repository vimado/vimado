-- bin/gen-qt.lua — vimado/tokens.lua -> qt/vimado-<theme>.conf per theme (the qt6ct
-- colour scheme with the theme's accent; the WM renders the live ink itself).
-- Usage: lua5.3 bin/gen-qt.lua <outdir> (make gen-qt), from the checkout root.
local qt = require("vimado.qt")
local kitty = require("vimado.kitty")

local dir = arg[1] or error("usage: lua5.3 bin/gen-qt.lua <outdir>")
for _, id in ipairs(qt.themes()) do
  local ok, err = kitty.write_atomic(("%s/vimado-%s.conf"):format(dir, id), qt.scheme(id))
  if not ok then
    io.stderr:write("gen-qt: ", err, "\n")
    os.exit(1)
  end
end
