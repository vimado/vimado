-- vimado/mcp/tools/tags.lua — MCP tools for tags and screens. Handlers read the
-- screen global at call time.
-- Ported from AwesomeCPWM (MIT) tools/tags.lua.
local schema = require("vimado.mcp.schema")
local config = require("vimado.config")
local settings = require("vimado.settings")
local aux = require("vimado.aux")

-- a tag's ink as vimado paints it (vimado/init.lua tag_ink)
local function tag_ink(t)
  return config.tag_inks and t.manga_ink or config.global_ink
end

local function rect(g) return { x = g.x, y = g.y, width = g.width, height = g.height } end

local SCREEN = { type = "integer", minimum = 1, description = "screen index (default: focused)" }
local TAG = { type = "integer", minimum = 1, maximum = 9, description = "tag index" }

local function layout_names()
  local names = {}
  for n in pairs(settings.LAYOUTS) do names[#names + 1] = n end
  table.sort(names)
  return names
end

-- screen n, or the focused one
local function pick_screen(n)
  if n == nil then return require("awful").screen.focused() end
  if n > screen.count() then return nil, "no screen " .. n end
  return screen[n]
end

local INKS = {}
for n in pairs(require("vimado.palette").ansi) do INKS[#INKS + 1] = n end
table.sort(INKS)

local function screens()
  local out = {}
  for i = 1, screen.count() do out[#out + 1] = screen[i] end
  return out
end

return {
  {
    name = "list_tags",
    description = "List every screen's tags: index, name, layout, vimado ink, selected, urgent, "
      .. "client count. Prefer this over wmctrl -d or awesome-client.",
    inputSchema = schema.object({}),
    handler = function()
      local out = {}
      for _, s in ipairs(screens()) do
        for _, t in ipairs(s.tags) do
          out[#out + 1] = { screen = s.index, index = t.index, name = t.name,
            layout = t.layout and t.layout.name, selected = t.selected, urgent = t.urgent or false,
            clients = #t:clients(), ink = tag_ink(t) }
        end
      end
      return { ok = true, result = { tags = out } }
    end,
  },
  {
    name = "list_screens",
    description = "List screens: geometry, workarea (minus bars), primary, selected tags, "
      .. "whether vimado's aux (side) bar is shown and whether it holds the focused window. "
      .. "Prefer this over xrandr --query.",
    inputSchema = schema.object({}),
    handler = function()
      local out = {}
      local focus = client.focus
      for _, s in ipairs(screens()) do
        local sel = {}
        for _, t in ipairs(s.selected_tags) do sel[#sel + 1] = t.name end
        out[#out + 1] = { index = s.index, primary = s == screen.primary,
          geometry = rect(s.geometry), workarea = rect(s.workarea), selected_tags = sel,
          aux_bar = s.myauxbar ~= nil and s.myauxbar.visible,
          focused_client = focus ~= nil and focus.screen == s }
      end
      return { ok = true, result = { screens = out } }
    end,
  },
  {
    name = "view_tag",
    description = "Show only tag `tag` (index) on a screen; vimado re-inks the chrome and "
      .. "wallpaper to its ink. Prefer this over wmctrl -s or xdotool set_desktop.",
    inputSchema = schema.object({ tag = TAG, screen = SCREEN }, { "tag" }),
    handler = function(args)
      local s, err = pick_screen(args.screen)
      if not s then return { ok = false, error = err } end
      local t = s.tags[args.tag]
      if not t then return { ok = false, error = "no tag " .. args.tag .. " on screen " .. s.index } end
      t:view_only()
      return { ok = true, result = { screen = s.index, tag = t.index, name = t.name, ink = tag_ink(t) } }
    end,
  },
  {
    name = "set_layout",
    description = "Set the layout of a tag (default: the screen's active tag). Names are "
      .. "awesome's: tile, tileleft, tilebottom, fair (columns), fairh (rows), spiral, "
      .. "dwindle, max. Lasts until restart; tags[i].layout in config.lua sets the default.",
    inputSchema = schema.object({ layout = { type = "string", enum = layout_names() }, tag = TAG, screen = SCREEN },
      { "layout" }),
    handler = function(args)
      local s, err = pick_screen(args.screen)
      if not s then return { ok = false, error = err } end
      local t
      if args.tag then t = s.tags[args.tag] else t = aux.primary_tag(s) end
      if not t then return { ok = false, error = "no tag " .. tostring(args.tag) .. " on screen " .. s.index } end
      require("awful").layout.set(require("vimado.layouts").by_name[args.layout], t)
      return { ok = true, result = { screen = s.index, tag = t.index, layout = t.layout.name } }
    end,
  },
  {
    name = "add_tag",
    description = "Add a tag after the last one on every screen (at most 9: mod+1..9). ink "
      .. "defaults to global_ink, layout to tile (tilebottom on a portrait screen). Lasts until "
      .. "restart; tags in config.lua set the list.",
    inputSchema = schema.object({
      name = { type = "string", minLength = 1, maxLength = 24 },
      ink = { type = "string", enum = INKS },
      layout = { type = "string", enum = layout_names() },
    }, { "name" }),
    handler = function(args)
      local tags, app_tags = settings.tags_add(config, args)
      if not tags then return { ok = false, error = app_tags } end
      local awful, layouts = require("awful"), require("vimado.layouts")
      local tdef = tags[#tags]
      for _, s in ipairs(screens()) do
        local portrait = aux.mode(s.geometry.width, s.geometry.height).orient == "horizontal"
        local t = awful.tag.add(tdef.name, { screen = s,
          layout = layouts.resolve(settings.tag_layout(tdef, portrait)) })
        t.manga_ink, t.manga_sfx = tdef.ink, config.wallpaper_sfx
      end
      config.tags, config.app_tags = tags, app_tags
      awesome.emit_signal("vimado::config_changed", { "tags" })
      return { ok = true, result = { index = #tags, name = tdef.name, ink = tdef.ink, count = #tags } }
    end,
  },
  {
    name = "delete_tag",
    description = "Delete tag `tag` (index) on every screen, only if no window is on it "
      .. "anywhere; tags after it move down one index (mod+N and app_tags follow). A viewed "
      .. "tag hands the view to another. Lasts until restart.",
    inputSchema = schema.object({ tag = TAG }, { "tag" }),
    handler = function(args)
      local i = args.tag
      local tags, app_tags = settings.tags_remove(config, i)
      if not tags then return { ok = false, error = app_tags } end
      local doomed = {}
      for _, s in ipairs(screens()) do
        local t = s.tags[i]
        if t then
          local n = #t:clients()
          if n > 0 then
            return { ok = false, error = ("tag %d on screen %d holds %d window%s"):format(i, s.index, n, n == 1 and "" or "s") }
          end
          doomed[#doomed + 1] = t
        end
      end
      local name = config.tags[i].name
      for _, t in ipairs(doomed) do
        -- the fallback only receives clients (none here: checked above, it is
        -- passed for any sticky one); a viewed tag's view is awful's pick:
        -- the screen's tag history, then the first tag
        local s = t.screen
        local fallback = s.tags[i == 1 and 2 or i - 1]
        if not t:delete(fallback, true) then
          return { ok = false, error = ("awesome refused to delete tag %d on screen %d"):format(i, s.index) }
        end
      end
      for _, r in ipairs(require("awful").rules.rules) do
        if r.vimado_app_tag then r.vimado_app_tag = settings.retag(r.vimado_app_tag, i) end
      end
      config.tags, config.app_tags = tags, app_tags
      awesome.emit_signal("vimado::config_changed", { "tags" })
      return { ok = true, result = { deleted = i, name = name, count = #tags } }
    end,
  },
}
