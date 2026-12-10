-- vimado/modes/normal/commands.lua — normal mode's other keys (#190): the
-- palette (vim's command line), media mode, client mode (z, ADR 0016), undo,
-- ZZ / ZQ. Pure.
local modal = require("vimado.modal")

local M = {}

function M.keys(cmd)
  return {
    -- the palette's grabber stacks over the mode: Escape hands the keys
    -- back, a row leaves the mode before it runs
    [":"] = { function() cmd.palette() end, label = "command palette", group = "launcher",
              doc = "command palette (`esc` returns to normal mode; running a row leaves it)" },
    -- media mode (vimado/mediamode.lua); its Escape comes back here
    M = { function() cmd.media() end, label = "media mode",
          description = "enter media mode", group = "modal", enters = "media",
          row = "`M` / `z`", doc = "[media mode](#media-mode) / [client mode](#client-mode)" },
    -- client mode (vimado/clientmode.lua): one client's state, move and size;
    -- vim's z commands set the window's view
    z = { function() cmd.client_mode() end, label = "client mode",
          description = "enter client mode", group = "modal", enters = "client", row = "`M` / `z`" },
    -- the changes (#191 on) return undo closures to vimado/modal
    u = { modal.undo, label = "undo", doc = "undo the last change (`3u`: the last three)" },
    Z = {
      label = "quit",
      Z = { function() end, exit = true, label = "leave normal mode", row = "`ZZ` / `ZQ`",
            doc = "leave normal mode / session dialog (leaves normal mode)" },
      -- ZQ means leave: a cancelled dialog shouldn't drop back into the mode
      Q = { function() cmd.session() end, exit = true, label = "session dialog", row = "`ZZ` / `ZQ`" },
    },
  }
end

return M
