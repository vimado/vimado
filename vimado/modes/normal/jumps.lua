-- vimado/modes/normal/jumps.lua — the jumplist keys (#190): ^O / ^I walk it,
-- '' and `` swap with the last jump. ' and ` stay sub-states so #164 adds
-- its letter marks to them ('a, `a). Pure.
local M = {}

local function times(ctx) return ctx.count or 1 end

function M.keys(cmd)
  local previous = { function() cmd.jump_previous() end, label = "previous position" }
  return {
    ["Control+o"] = { function(ctx) cmd.jump_back(times(ctx)) end, label = "jump back" },
    ["Control+i"] = { function(ctx) cmd.jump_forward(times(ctx)) end, label = "jump forward" },
    ["'"] = { label = "mark", ["'"] = previous },
    ["`"] = { label = "mark", ["`"] = previous },
  }
end

return M
