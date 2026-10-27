-- bin/gen-kitty.lua — vimado/tokens.lua -> one kitty/vimado-<theme>.conf per theme.
-- Usage: lua5.3 bin/gen-kitty.lua <outdir> (make gen-kitty), from the checkout root.
local kitty = require("vimado.kitty")

local dir = arg[1] or error("usage: lua5.3 bin/gen-kitty.lua <outdir>")
for _, id in ipairs(kitty.themes()) do
  local path = ("%s/vimado-%s.conf"):format(dir, id)
  local ok, err = kitty.write_atomic(path, kitty.render(id))
  if not ok then
    io.stderr:write("gen-kitty: ", err, "\n")
    os.exit(1)
  end
end
