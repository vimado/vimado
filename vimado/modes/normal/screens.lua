-- vimado/modes/normal/screens.lua — screens as vim's tabpages (#190): gt / gT
-- the next / previous screen, {n}gt screen n; g> / g< swap every tag with
-- the next / previous screen, as :tabmove moves a tabpage (#218). Pure.
local M = {}

function M.keys(cmd)
  return {
    g = {
      t = { function(ctx)
        if ctx.count then cmd.screen_to(ctx.count) else cmd.screen(1) end
      end, label = "next screen (n: screen n)",
        global = "mod+Control+j", description = "focus next screen", group = "screen" },
      T = { function(ctx) cmd.screen(-(ctx.count or 1)) end, label = "previous screen",
        global = "mod+Control+k", description = "focus previous screen", group = "screen" },
      [">"] = { function() cmd.screen_swap(1) end, label = "swap tags with next screen" },
      ["<"] = { function() cmd.screen_swap(-1) end, label = "swap tags with previous screen" },
    },
  }
end

return M
