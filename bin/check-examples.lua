-- bin/check-examples.lua — each examples/*/config.lua must load and validate as vimado loads
-- the user file (settings.check_user): no awesome needed. Usage: lua5.3 bin/check-examples.lua
-- <config.lua>... (make check-examples), from the checkout root.
local settings = require("vimado.settings")

local bad = 0
for _, path in ipairs(arg) do
  local err = settings.check_user(path)
  if err then
    io.stderr:write("check-examples: ", err, "\n")
    bad = bad + 1
  end
end
if bad > 0 then os.exit(1) end
print(("check-examples: %d configs ok"):format(#arg))
