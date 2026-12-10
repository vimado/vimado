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
        description = "focus next screen", group = "screen",
        row = "`gt` / `gT` / `{n}gt`", doc = "next / previous screen / screen n" },
      T = { function(ctx) cmd.screen(-(ctx.count or 1)) end, label = "previous screen",
        description = "focus previous screen", group = "screen", row = "`gt` / `gT` / `{n}gt`" },
      [">"] = { function() cmd.screen_swap(1) end, label = "swap tags with next screen", row = "`g>` / `g<`",
        doc = "swap every tag, with its view, with the next / previous screen, and follow (multi-head; vim's "
          .. "`:tabmove`)" },
      ["<"] = { function() cmd.screen_swap(-1) end, label = "swap tags with previous screen", row = "`g>` / `g<`" },
    },
  }
end

return M
