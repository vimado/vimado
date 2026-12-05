-- vimado/modes/normal/motions.lua — normal mode's motion keys (#190): every
-- vimado/document motion plus ; and , move the cursor (cmd.motion). Pure.
local normal = require("vimado.modes.normal")

local M = {}

function M.keys(cmd, shared)
  local kt = normal.motion_keys(function(name, count, arg) return cmd.motion(name, count, arg) end, shared)
  -- mod+; is the modal entry key (config.modal.key): ; gets no global
  kt[";"].global = false
  -- mod+w is the window prefix (^W, ADR 0016)
  kt.w.global = false
  return kt
end

return M
