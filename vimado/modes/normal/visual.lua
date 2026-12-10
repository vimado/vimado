-- vimado/modes/normal/visual.lua — v / V enter visual mode (#160, vimado/visualmode.lua):
-- v selects clients from here, V whole lines. Pure.
local M = {}

function M.keys(cmd)
  return {
    v = { function() cmd.visual("v") end, label = "visual: clients", group = "modal", enters = "visual",
          row = "`v` / `V`", doc = "[visual mode](#visual-mode)" },
    V = { function() cmd.visual("V") end, label = "visual: lines", group = "modal", enters = "visual",
          row = "`v` / `V`" },
  }
end

return M
