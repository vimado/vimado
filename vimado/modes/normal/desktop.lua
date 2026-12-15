-- vimado/modes/normal/desktop.lua — the desktop conventions as root keys (ADR
-- 0016): r launcher, Return terminal, space / S-space layout cycle, Tab the
-- previous client, BackSpace the last line. vimado/bindings.lua binds each as
-- mod+<key>, so mod+r, mod+Return, mod+space and mod+Tab keep their meaning.
-- 0014's space leader is gone: its other actions live in the modes (client
-- mode z, tag mode t, Z, media). Labels are the binding ids (list_keys, the
-- keys knob, send_keys). Pure.
local luacompat = require("vimado.luacompat")
local M = {}

function M.keys(cmd)
  local function call(name, label, group, ...)
    local args = luacompat.pack(...)
    return { function() cmd[name](luacompat.unpack(args, 1, args.n)) end, label = label, group = group }
  end
  local kt = {
    -- a launch leaves the mode (a launcher_cmd may grab the keyboard)
    r = { function() cmd.launcher() end, label = "launcher", group = "launcher", exit = true },
    Return = call("terminal", "terminal", "launcher"),
    space = call("layout_cycle", "next layout", "layout", 1),
    ["Shift+space"] = call("layout_cycle", "prev layout", "layout", -1),
    Tab = call("focus_back", "focus previous client", "client"),
    BackSpace = call("tag_last", "view last tag", "tag"),
  }
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272)
  kt.r.row, kt.Return.row = "`r` / `enter`", "`r` / `enter`"
  kt.r.doc = "launcher (leaves normal mode) / terminal"
  kt.space.row, kt["Shift+space"].row = "`space` / `S-space`", "`space` / `S-space`"
  kt.space.doc = "next / previous layout (the switcher pops up)"
  kt.BackSpace.row, kt.Tab.row = "`backspace` / `tab`", "`backspace` / `tab`"
  kt.BackSpace.doc = "the last viewed line / the previously focused client"
  return kt
end

return M
