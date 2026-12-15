-- vimado/modes/normal/lines.lua — moving a client between lines (ADR 0015,
-- 0016): >{n} to line n, >o / >O to a new line below / above. And the
-- globals whose keys are digits: in normal mode a digit is a count, so
-- mod+n can't be derived from a key (vimado/bindings.lua). They feed key paths
-- instead: mod+n is {n}G, mod+shift+n is >{n}, mod+ctrl+n is t{n}. They
-- bind keycodes (#10..#18), so they hold on any layout. The ids stay the
-- 0014 ones ("view tag 3"): send_keys and the keys knob use them. Pure.
local luacompat = require("vimado.luacompat")
local M = {}

function M.keys(cmd)
  local function call(name, label, ...)
    local args = luacompat.pack(...)
    return { function() cmd[name](luacompat.unpack(args, 1, args.n)) end, label = label }
  end
  local move = {
    label = "move to line",
    -- docs/KEYBINDINGS.md's row (bin/gen-keys.lua, #272)
    row = "`>{n}` / `>o` / `>O`",
    doc = "move the client to line n (past the last line: a new line at the end) / to a new line below / above, "
      .. "and follow it",
    o = call("send_new_line", "move to new line", 1),
    O = call("send_new_line", "move to new line above", -1),
  }
  for i = 1, 9 do move[tostring(i)] = call("move_to_tag", "move to tag " .. i, i) end
  return { [">"] = move }
end

-- the key-path globals: { id, global, keys, group, row, doc } (row / doc:
-- docs/KEYBINDINGS.md's global keys, bin/gen-keys.lua, #272)
function M.globals()
  local out = {}
  for i = 1, 9 do
    local code, n = "#" .. (i + 9), tostring(i)
    local first = i == 1 or nil
    out[#out + 1] = { id = "view tag " .. i, global = "mod+" .. code, keys = { n, "G" }, group = "tag",
                      row = "`mod+1..9`", doc = first and "view line n (past the last line: the last one)" }
    out[#out + 1] = { id = "view tag " .. i .. " alongside", global = "mod+Control+" .. code,
                      keys = { "t", n }, group = "tag", row = "`mod+ctrl+1..9`", doc = first and "view line n alongside" }
    out[#out + 1] = { id = "move to tag " .. i, global = "mod+Shift+" .. code, keys = { ">", n }, group = "tag",
                      row = "`mod+shift+1..9`",
                      doc = first and "move the client to line n (past the last line: a new line at the end)" }
  end
  return out
end

return M
