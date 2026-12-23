-- Global keys (docs/CUSTOMIZING.md "Keys"): a key path into normal mode, or your own action.
local function opacity_step(delta)
  return function(ctx)
    local c = ctx.client
    if c then c.opacity = math.min(1, math.max(0.2, (c.opacity or 1) + delta)) end
  end
end

return {
  ["mod+F12"] = { "`", "t" },          -- the terminal scratchpad
  ["mod+Insert"] = { "Z", "s" },       -- key help
  ["mod+F10"] = { label = "opacity down", run = opacity_step(-0.05) },
  ["mod+F11"] = { label = "opacity up", run = opacity_step(0.05) },
}
