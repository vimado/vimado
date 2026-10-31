-- vimado/mcp/tools/tags.lua — MCP tools for tags and screens. Handlers read the
-- screen global at call time.
-- Ported from AwesomeCPWM (MIT) tools/tags.lua.
local schema = require("vimado.mcp.schema")
local config = require("vimado.config")

-- a tag's ink as vimado paints it (vimado/init.lua tag_ink)
local function tag_ink(t)
  return config.tag_inks and t.manga_ink or config.global_ink
end

local function rect(g) return { x = g.x, y = g.y, width = g.width, height = g.height } end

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
}
