-- vimado/mcp/tools/vimado.lua — MCP tools for vimado's own state: theme, skin,
-- density, inks, per-tag layout and wallpaper, and config checks that go
-- through vimado.settings (defaults < config.lua < setup{}) like the startup does.
local schema = require("vimado.mcp.schema")
local config = require("vimado.config")
local settings = require("vimado.settings")
local palette = require("vimado.palette")
local ink = require("vimado.ink")

-- the live layout of tag i on the primary screen, if it exists
local function live_layout(i)
  local s = screen.primary
  local t = s and s.tags[i]
  return t and t.layout and t.layout.name
end

return {
  {
    name = "vimado_state",
    description = "vimado's live state: theme, skin, density, current accent ink, per-tag "
      .. "inks, layouts and wallpapers, keyhint, vimado AI on, and which MCP tiers/tools this "
      .. "agent is allowed.",
    inputSchema = schema.object({}),
    handler = function()
      local tags = {}
      for i, tdef in ipairs(config.tags) do
        local wall = settings.wallpaper(config, i, os.getenv("HOME"))
        tags[i] = { index = i, name = tdef.name, ink = tdef.ink,
          layout = live_layout(i) or settings.tag_layout(tdef, false),
          wallpaper = { mode = wall.mode, image = wall.image, custom = wall.custom } }
      end
      return { ok = true, result = {
        theme = config.theme, skin = palette.skin, density = config.density,
        ink = ink.current().name, tag_inks = config.tag_inks, global_ink = config.global_ink,
        keyhint = config.keyhint, ai = config.ai ~= false,
        mcp_allow = type(config.mcp) == "table" and config.mcp.allow or nil, tags = tags,
      } }
    end,
  },
  {
    name = "vimado_config_validate",
    description = "Check a partial vimado config (same keys as ~/.config/vimado/config.lua) "
      .. "against the live one without applying it. Returns valid, or the first error.",
    inputSchema = schema.object({ overlay = { type = "object" } }, { "overlay" }),
    handler = function(args)
      local err = settings.validate(args.overlay, settings.merge(config, args.overlay))
      if err then return { ok = true, result = { valid = false, error = err } } end
      return { ok = true, result = { valid = true } }
    end,
  },
}
