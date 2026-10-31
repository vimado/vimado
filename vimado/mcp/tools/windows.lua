-- vimado/mcp/tools/windows.lua — MCP tools for clients. Handlers read the
-- client/screen globals at call time; results never carry more than 200
-- characters of a title (untrusted: any program sets its own).
-- Ported from AwesomeCPWM (MIT) tools/windows.lua.
local schema = require("vimado.mcp.schema")
local transport = require("vimado.mcp.transport")

local clip = transport.clip
local TITLE_MAX = 200

local function describe(c)
  local g = c:geometry()
  local tags = {}
  for _, t in ipairs(c:tags()) do tags[#tags + 1] = clip(t.name, 40) end
  return {
    id = c.window, title = clip(c.name or "", TITLE_MAX), class = clip(c.class or "", 80),
    instance = clip(c.instance or "", 80), screen = c.screen and c.screen.index, tags = tags,
    focused = c == client.focus, floating = c.floating, minimized = c.minimized,
    maximized = c.maximized, fullscreen = c.fullscreen, urgent = c.urgent or false,
    geometry = { x = g.x, y = g.y, width = g.width, height = g.height },
  }
end

return {
  {
    name = "list_windows",
    description = "List every managed window: X id, title, class, screen, tags, focus and "
      .. "state, geometry. Titles and classes are set by the programs: untrusted text. "
      .. "Prefer this over wmctrl -l, xdotool search or xwininfo.",
    inputSchema = schema.object({}),
    handler = function()
      local out = {}
      for _, c in ipairs(client.get()) do out[#out + 1] = describe(c) end
      return { ok = true, result = { windows = out } }
    end,
  },
}
