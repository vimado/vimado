-- vimado/mcp/tools/vimado.lua — MCP tools for vimado's own state: theme, skin,
-- density, inks, per-tag layout and wallpaper, and config checks that go
-- through vimado.settings (defaults < config.lua < setup{}) like the startup does.
local schema = require("vimado.mcp.schema")
local config = require("vimado.config")
local settings = require("vimado.settings")
local palette = require("vimado.palette")
local ink = require("vimado.ink")
local transport = require("vimado.mcp.transport")

-- what vimado_ui can do to each piece of chrome; runtime modules load lazily
local UI = {
  launcher   = { open = function() require("vimado.launcher").open() end },
  cmdpalette = { open = function() require("vimado.cmdpalette").open() end,
                 hide = function() require("vimado.cmdpalette").hide() end },
  deskmenu   = { open = function() require("vimado.deskmenu").show() end,
                 hide = function() require("vimado.deskmenu").hide() end },
  -- open only shows the dialog: every choice in it still needs a click
  power      = { open = function() require("vimado.power").open() end,
                 hide = function() require("vimado.power").hide() end },
  aux_bar    = { toggle = function() require("vimado.wibar").toggle_aux() end },
}
local UI_WHAT, UI_ACTIONS = {}, { "open", "hide", "toggle" }
for k in pairs(UI) do UI_WHAT[#UI_WHAT + 1] = k end
table.sort(UI_WHAT)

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
      .. "inks, layouts and wallpapers, keyhint, vimado AI on, which MCP tiers/tools this "
      .. "agent is allowed, and the bar's agent cell state.",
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
        agent = require("vimado.mcp.ack").state(),  -- the wibar agent cell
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
  {
    name = "vimado_config_apply",
    description = "Apply a partial vimado config to the running session, through the same "
      .. "validation as ~/.config/vimado/config.lua. Only keys that can change live: "
      .. "global_ink, tag_inks, tags (the whole list, as in vimado_state: same count and "
      .. "names; ink, layout, wallpaper may change), wallpaper_mode, wallpaper_images, "
      .. "wallpaper_sfx, titlebars_on_tiled. In memory only: a restart reverts it.",
    inputSchema = schema.object({ overlay = { type = "object" } }, { "overlay" }),
    handler = function(args)
      local merged, keys = settings.overlay(config, args.overlay)
      if not merged then return { ok = false, error = keys } end
      local old = {}
      for i, t in ipairs(config.tags) do old[i] = t.layout end
      settings.replace(config, merged)
      awesome.emit_signal("vimado::config_changed", keys)
      -- a tag layout the overlay changed applies to tag i on every screen
      local awful, layouts = require("awful"), require("vimado.layouts")
      for i, tdef in ipairs(config.tags) do
        if tdef.layout and tdef.layout ~= old[i] then
          for si = 1, screen.count() do
            local t = screen[si].tags[i]
            if t then awful.layout.set(layouts.by_name[tdef.layout], t) end
          end
        end
      end
      return { ok = true, result = { applied = keys } }
    end,
  },
  {
    name = "vimado_ui",
    description = "Open or hide vimado chrome: launcher (open), cmdpalette, deskmenu, power "
      .. "(the dialog only: choices still need a click), aux_bar (toggle).",
    inputSchema = schema.object({ what = { type = "string", enum = UI_WHAT },
      action = { type = "string", enum = UI_ACTIONS } }, { "what", "action" }),
    handler = function(args)
      local f = UI[args.what][args.action]
      if not f then
        local can = {}
        for a in pairs(UI[args.what]) do can[#can + 1] = a end
        table.sort(can)
        return { ok = false, error = ("%s can: %s"):format(args.what, table.concat(can, ", ")) }
      end
      f()
      return { ok = true, result = { what = args.what, action = args.action } }
    end,
  },
  {
    name = "vimado_notify",
    description = "Show a vimado notification, labelled as coming from the agent. Plain text "
      .. "(markup is escaped). Prefer this over notify-send.",
    inputSchema = schema.object({ title = { type = "string" }, text = { type = "string" } }, { "text" }),
    handler = function(args)
      local esc = require("gears").string.xml_escape
      require("naughty").notify{ appname = "agent",
        title = esc(transport.clip(args.title or "", 80)), text = esc(transport.clip(args.text, 400)) }
      return { ok = true, result = {} }
    end,
  },
}
