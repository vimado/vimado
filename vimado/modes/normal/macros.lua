-- vimado/modes/normal/macros.lua — vim macros (#281): q{a-z} records into a
-- macro register, q{A-Z} appends, q again stops (vimado/modes.lua catches it
-- before this table: q is a sub-state here). @{a-z} replays, {n}@a n times,
-- @@ the last one. @ has no global: mod+shift+2 is the tag-move key.
-- Pure.
local M = {}

function M.keys(cmd)
  local function record(ctx) return cmd.macro_record(ctx.key) end
  local function play(ctx) return cmd.macro_play(ctx.key, ctx.count) end
  return {
    q = { label = "record macro", patterns = { { "%a", { record, label = "record into" } } } },
    ["@"] = { label = "replay macro", ["@"] = { play, label = "last macro" },
              patterns = { { "%a", { play, label = "replay" } } } },
  }
end

return M
