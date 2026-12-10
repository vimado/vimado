-- vimado/modes/normal/jumps.lua — the jumplist keys (#190): ^O / ^I walk it,
-- '' swaps with the last jump. ' stays a sub-state so #164 adds its letter
-- marks to it ('a); vim's ` is dropped, ' does the same here (no columns to
-- keep; ADR 0016). gu jumps to the urgent client. Pure.
local M = {}

local function times(ctx) return ctx.count or 1 end

function M.keys(cmd)
  -- docs/KEYBINDINGS.md's row (bin/gen-keys.lua, #272)
  local ROW = "`^O` / `^I`, `''`"
  local previous = { function() cmd.jump_previous() end, label = "previous position", row = ROW }
  return {
    ["Control+o"] = { function(ctx) cmd.jump_back(times(ctx)) end, label = "jump back", row = ROW,
      doc = "back / forward through jumps (`G`, `gg`, `{`, `}`, `*`, `#`); back to the last one (vim's `` ` `` "
        .. "is gone: `'` does the same here). Jumps follow their line when lines above it come or go; a jump on "
        .. "a deleted line is dropped" },
    ["Control+i"] = { function(ctx) cmd.jump_forward(times(ctx)) end, label = "jump forward", row = ROW },
    -- the urgent client is a jump too (ADR 0016), next to gt / gT
    g = { u = { function() cmd.urgent() end, label = "jump to urgent client", doc = "jump to the urgent client" } },
    ["'"] = { label = "mark", ["'"] = previous },
  }
end

return M
