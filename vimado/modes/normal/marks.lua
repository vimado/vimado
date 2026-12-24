-- vimado/modes/normal/marks.lua — letter marks (#164): m{a-z} marks the focused
-- client, '{a} jumps to it, across tags. '' is in jumps.lua; the ' sub-states
-- merge. Uppercase keys do nothing (no uppercase marks).
-- Pure.
local M = {}

function M.keys(cmd)
  local function set(ctx) cmd.mark_set(ctx.key) end
  local function jump(ctx) return cmd.mark_jump(ctx.key) end
  -- docs/KEYBINDINGS.md's row (bin/gen-keys.lua, #272): m{a-z} and '{a-z}
  local ROW = "`m{a-z}`, `'{a-z}`"
  return {
    m = { label = "set mark", patterns = { { "%a", { set, label = "set mark" } } }, row = ROW,
          doc = "mark the focused client / jump to it, across lines; the letters show as a bubble on its task and "
            .. "in the nahui titlebar; kept across a restart, dropped with the client; while `'` waits for the letter a box "
            .. "lists the marks with their line numbers (hidden once the letter is typed or the key is cancelled)" },
    ["'"] = { label = "mark", patterns = { { "%a", { jump, label = "jump to mark" }, row = ROW } } },
  }
end

return M
