-- vimado/modes/normal/insert.lua — the insert keys (#192, ADR 0012): a A I o O
-- launch an app and place its client after the cursor, at the line's end, as
-- master, or on the next / previous empty line (vimado/placement.lua); i goes
-- back to insert mode in the focused client. They all leave the mode: the
-- app takes the keys (a launcher_cmd may grab the keyboard). Pure.
local M = {}

function M.keys(cmd)
  local function launch(kind, label)
    return { function() cmd.insert(kind) end, exit = true, label = label, group = "launcher" }
  end
  return {
    -- no global: from insert mode, mod+i would do nothing
    i = { function() end, exit = true, label = "insert mode", global = false },
    a = launch("a", "launch after the cursor"),
    A = launch("A", "launch at the end of the line"),
    I = launch("I", "launch as master"),
    o = launch("o", "launch on the next empty line"),
    O = launch("O", "launch on the previous empty line"),
  }
end

return M
