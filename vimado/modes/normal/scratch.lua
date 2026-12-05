-- vimado/modes/normal/scratch.lua — the scratchpad leader (#287): ` then an
-- entry's key toggles it (vimado/scratchpad.lua); mod+` then the key as a
-- global (ADR 0016's derived root keys). A toggle leaves the mode, as a
-- launch does: the shown window takes the keys. No `scratch` knob, no
-- leader. Pure.
local scratch = require("vimado.scratch")

local M = {}

M.LEADER = "`"

function M.keys(cmd)
  local list = scratch.entries(require("vimado.config").scratch)
  if #list == 0 then return {} end
  local sub = { label = "scratchpads" }
  for _, it in ipairs(list) do
    local name = it.name
    sub[it.entry.key] = { function() cmd.scratch(name) end, exit = true, label = name }
  end
  return { [M.LEADER] = sub }
end

return M
