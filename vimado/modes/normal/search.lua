-- vimado/modes/normal/search.lua — client search (#193): `/` opens the palette
-- scoped to windows and jumps to the pick, remembering the query in
-- shared.search; n / N (bound by normal.ARGS, as ; and ,) repeat it. Pure.
local M = {}

function M.keys(cmd, shared)
  return {
    ["/"] = { function() cmd.search(function(query) shared.search = query end) end,
      label = "search clients", row = "`/`, `n` / `N`",
      doc = "search clients: `/` opens the palette scoped to windows (class or name) and jumps to the pick, "
        .. "then returns to normal mode; `n` / `N` go to the next / previous match of the last query, wrapping "
        .. "across lines (a jump; also a motion: `dn`)" },
  }
end

return M
