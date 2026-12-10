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
  local kt = {
    -- no global: from insert mode, mod+i would do nothing
    i = { function() end, exit = true, label = "insert mode", global = false,
          doc = "leave normal mode into the focused client" },
    a = launch("a", "launch after the cursor"),
    A = launch("A", "launch at the end of the line"),
    I = launch("I", "launch as master"),
    o = launch("o", "launch on the next empty line"),
    O = launch("O", "launch on the previous empty line"),
  }
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272)
  kt.a.row, kt.A.row, kt.I.row = "`a` / `A` / `I`", "`a` / `A` / `I`", "`a` / `A` / `I`"
  kt.a.doc = "launch an app, placed after the cursor / at the end of the line / as master (leaves normal mode; "
    .. "vimado spawns the pick, so the window of that process, a child of it or its startup id is placed if it maps "
    .. "within 5 s; if the process exits 0 first, a hand-off to a running instance (Firefox, `kitty "
    .. "--single-instance`, Electron), the first app window in those 5 s is; after Escape nothing is; a "
    .. "`launcher_cmd` places the first app window that maps while it runs or within 5 s of it exiting 0, none "
    .. "after any other exit)"
  kt.o.row, kt.O.row = "`o` / `O`", "`o` / `O`"
  kt.o.doc = "launch an app onto a new line below / above (an empty neighbour line is reused; the line is made "
    .. "when the app maps, so a cancelled launch leaves none)"
  return kt
end

return M
