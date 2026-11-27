-- vimado/modes/normal/search.lua — client search (#193): `/` opens the palette
-- scoped to windows and jumps to the pick, remembering the query in
-- shared.search; n / N (bound by normal.ARGS, as ; and ,) repeat it. Pure.
local M = {}

function M.keys(cmd, shared)
  return {
    ["/"] = { function() cmd.search(function(query) shared.search = query end) end,
      label = "search clients" },
  }
end

return M
