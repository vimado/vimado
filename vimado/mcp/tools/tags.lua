-- vimado/mcp/tools/tags.lua — MCP tools for tags (the document's lines, ADR 0015)
-- and screens. Handlers read the screen global at call time.
-- Ported from AwesomeCPWM (MIT) tools/tags.lua.
local schema = require("vimado.mcp.schema")
local config = require("vimado.config")
local settings = require("vimado.settings")
local aux = require("vimado.aux")
local lines = require("vimado.lines")

-- a line's ink as vimado paints it: its paragraph's (#229), nil = global_ink
local function tag_ink(t) return lines.resolve(t.vimado_ink, config.global_ink) end

local function liner() return require("vimado.liner") end

local function rect(g) return { x = g.x, y = g.y, width = g.width, height = g.height } end

local SCREEN = { type = "integer", minimum = 1, description = "screen index (default: focused)" }
local TAG = { type = "integer", minimum = 1, maximum = 100, description = "line (tag) index" }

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

local function screens()
  local out = {}
  for i = 1, screen.count() do out[#out + 1] = screen[i] end
  return out
end

return {
  {
    name = "list_tags",
    description = "List every screen's tags (the document's lines, ADR 0015): index, name "
      .. "(the user's :rename name, absent when unnamed), label (\"2 firefox\": the name, else "
      .. "the master's class), layout, vimado ink, selected, urgent, client count, fold (id of its "
      .. "line fold, #231), folded (that fold is closed) and hidden (a closed fold's line under its first). Prefer this "
      .. "over wmctrl -d or awesome-client.",
    inputSchema = schema.object({}),
    handler = function()
      local out = {}
      for _, s in ipairs(screens()) do
        for _, t in ipairs(s.tags) do
          out[#out + 1] = { screen = s.index, index = t.index, name = t.vimado_name,
            label = lines.label(t.index, t.name), layout = t.layout and t.layout.name, selected = t.selected,
            urgent = t.urgent or false, clients = #t:clients(), ink = tag_ink(t),
            fold = t.vimado_fold, folded = t.vimado_fold_closed or nil, hidden = t.hide or nil }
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
        for _, t in ipairs(s.selected_tags) do sel[#sel + 1] = lines.label(t.index, t.name) end
        out[#out + 1] = { index = s.index, primary = s == screen.primary,
          geometry = rect(s.geometry), workarea = rect(s.workarea), selected_tags = sel,
          gutter = s.mygutter ~= nil and s.mygutter.visible,
          focused_client = focus ~= nil and focus.screen == s }
      end
      return { ok = true, result = { screens = out } }
    end,
  },
  {
    name = "view_tag",
    description = "Show only line `tag` (index) on a screen. Prefer this over wmctrl -s or "
      .. "xdotool set_desktop.",
    inputSchema = schema.object({ tag = TAG, screen = SCREEN }, { "tag" }),
    handler = function(args)
      local s, err = pick_screen(args.screen)
      if not s then return { ok = false, error = err } end
      local t = s.tags[args.tag]
      if not t then return { ok = false, error = "no tag " .. args.tag .. " on screen " .. s.index } end
      t:view_only()
      return { ok = true, result = { screen = s.index, tag = t.index, label = lines.label(t.index, t.name), ink = tag_ink(t) } }
    end,
  },
  {
    name = "set_layout",
    description = "Set the layout of a tag (default: the screen's active tag). Names are "
      .. "awesome's: scroll (columns on a strip past the screen edge), tile, tileleft, tilebottom, fair (columns), "
      .. "fairh (rows), bsp (splits the focused), spiral, dwindle, max. A new line takes scroll (tilebottom on a "
      .. "portrait screen).",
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
    description = "Add an empty line (tag) after the last one on a screen (default: the "
      .. "focused one), up to max_lines. name: as :rename (unset: the master labels it); "
      .. "layout defaults to tile (tilebottom on a portrait screen). Lines are dynamic "
      .. "(ADR 0015): an empty line goes once a client has come and left.",
    inputSchema = schema.object({
      name = { type = "string", minLength = 1, maxLength = 32 },
      layout = { type = "string", enum = layout_names() },
      screen = SCREEN,
    }),
    handler = function(args)
      local s, err = pick_screen(args.screen)
      if not s then return { ok = false, error = err } end
      if #s.tags >= config.max_lines then
        return { ok = false, error = ("screen %d has max_lines (%d) lines"):format(s.index, config.max_lines) }
      end
      local layout = args.layout and require("vimado.layouts").by_name[args.layout]
      local t = liner().insert(s, #s.tags + 1, { name = args.name, layout = layout })
      if not t then return { ok = false, error = "no line added" } end
      return { ok = true, result = { screen = s.index, index = t.index, label = lines.label(t.index, t.name), count = #s.tags } }
    end,
  },
  {
    name = "delete_tag",
    description = "Delete line `tag` (index) on a screen (default: the focused one), only if "
      .. "no window is on it; the lines after it move up one index. The last line stays.",
    inputSchema = schema.object({ tag = TAG, screen = SCREEN }, { "tag" }),
    handler = function(args)
      local s, err = pick_screen(args.screen)
      if not s then return { ok = false, error = err } end
      local i, t = args.tag, s.tags[args.tag]
      if not t then return { ok = false, error = ("no line %d on screen %d"):format(i, s.index) } end
      local n = 0
      for _, c in ipairs(t:clients()) do if not c.vimado_cut then n = n + 1 end end
      if n > 0 then
        return { ok = false, error = ("line %d on screen %d holds %d window%s"):format(i, s.index, n, n == 1 and "" or "s") }
      end
      local label = lines.label(t.index, t.name)
      if not liner().delete(t) then
        return { ok = false, error = ("line %d is screen %d's last"):format(i, s.index) }
      end
      return { ok = true, result = { deleted = i, label = label, count = #s.tags } }
    end,
  },
}
