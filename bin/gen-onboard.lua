-- bin/gen-onboard.lua — vimado/tokens.lua -> onboard/vimado-<theme>.{theme,colors}.
-- Usage: lua5.3 bin/gen-onboard.lua <outdir> (make gen-onboard), from the checkout root.
local onboard = require("vimado.onboard")
local write = require("vimado.kitty").write_atomic

local dir = arg[1] or error("usage: lua5.3 bin/gen-onboard.lua <outdir>")
for _, id in ipairs(onboard.themes()) do
  for file, text in pairs(onboard.files(id)) do
    local ok, err = write(dir .. "/" .. file, text)
    if not ok then
      io.stderr:write("gen-onboard: ", err, "\n")
      os.exit(1)
    end
  end
end
