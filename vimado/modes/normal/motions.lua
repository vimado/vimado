-- vimado/modes/normal/motions.lua — normal mode's motion keys (#190): every
-- vimado/document motion plus ; and , move the cursor (cmd.motion). Pure.
local normal = require("vimado.modes.normal")

local M = {}

function M.keys(cmd, shared)
  return normal.motion_keys(function(name, count, arg) cmd.motion(name, count, arg) end, shared)
end

return M
