-- vimado/modes/normal/marks.lua — letter marks (#164): m{a-z} marks the focused
-- client, '{a} and `{a} jump to it, across tags. '' and `` are in jumps.lua;
-- the ' and ` sub-states merge. Uppercase keys do nothing (no uppercase marks).
-- Pure.
local M = {}

function M.keys(cmd)
  local function set(ctx) cmd.mark_set(ctx.key) end
  local function jump(ctx) cmd.mark_jump(ctx.key) end
  return {
    m = { label = "set mark", patterns = { { "%a", { set, label = "set mark" } } } },
    ["'"] = { label = "mark", patterns = { { "%a", { jump, label = "jump to mark" } } } },
    ["`"] = { label = "mark", patterns = { { "%a", { jump, label = "jump to mark" } } } },
  }
end

return M
