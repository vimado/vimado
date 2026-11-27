-- vimado/modes/normal/screens.lua — screens as vim's tabpages (#190): gt / gT
-- the next / previous screen, {n}gt screen n. Pure.
local M = {}

function M.keys(cmd)
  return {
    g = {
      t = { function(ctx)
        if ctx.count then cmd.screen_to(ctx.count) else cmd.screen(1) end
      end, label = "next screen (n: screen n)" },
      T = { function(ctx) cmd.screen(-(ctx.count or 1)) end, label = "previous screen" },
    },
  }
end

return M
