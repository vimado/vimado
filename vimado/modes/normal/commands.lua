-- vimado/modes/normal/commands.lua — normal mode's other keys (#190): the
-- palette (vim's command line), media mode, undo, ZZ / ZQ. Pure.
local modal = require("vimado.modal")

local M = {}

function M.keys(cmd)
  return {
    -- the palette's grabber stacks over the mode: Escape hands the keys
    -- back, a row leaves the mode before it runs
    [":"] = { function() cmd.palette() end, label = "command palette", global = "mod+p", group = "launcher" },
    -- media mode (vimado/mediamode.lua); its Escape comes back here
    M = { function() cmd.media() end, label = "media mode",
          global = "mod+Shift+m", description = "enter media mode", group = "modal" },
    -- the changes (#191 on) return undo closures to vimado/modal
    u = { modal.undo, label = "undo" },
    Z = {
      label = "quit",
      Z = { function() end, exit = true, label = "leave normal mode" },
      -- ZQ means leave: a cancelled dialog shouldn't drop back into the mode
      Q = { function() cmd.session() end, exit = true, label = "session dialog" },
    },
  }
end

return M
