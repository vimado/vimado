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
    -- row / doc: docs/KEYBINDINGS.md's (bin/gen-keys.lua, #272)
    q = { label = "record macro", patterns = { { "%a", { record, label = "record into" } } },
          row = "`q{a-z}`, `q{A-Z}`, `q`",
          doc = "record a [macro](#macros) into that letter / append to it; `q` again stops (the chip shows an `@a` badge)" },
    ["@"] = { label = "replay macro", ["@"] = { play, label = "last macro" },
              patterns = { { "%a", { play, label = "replay" } } }, row = "`@{a-z}`, `@@`",
              doc = "replay that macro (`3@a`: three times) / the last one replayed" },
  }
end

return M
