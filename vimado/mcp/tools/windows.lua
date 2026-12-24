-- vimado/mcp/tools/windows.lua — MCP tools for clients. Handlers read the
-- client/screen globals at call time. Titles (mail subjects, URLs, typed
-- commands) are withheld without the private tier; shown, never more than
-- 200 characters (untrusted: any program sets its own).
-- Ported from AwesomeCPWM (MIT) tools/windows.lua.
local schema = require("vimado.mcp.schema")
local transport = require("vimado.mcp.transport")
local policy = require("vimado.mcp.policy")
local config = require("vimado.config")
local compat = require("vimado.compat")

local clip = transport.clip
local TITLE_MAX = 200

local function describe(c, reveal)
  local g = c:geometry()
  local tags = {}
  for _, t in ipairs(c:tags()) do tags[#tags + 1] = clip(t.name or "", 40) end
  return {
    id = compat.client_id(c), class = clip(c.class or "", 80),
    title = reveal and clip(c.name or "", TITLE_MAX) or nil,
    instance = clip(c.instance or "", 80), screen = c.screen and c.screen.index, tags = tags,
    focused = c == client.focus, floating = c.floating, minimized = c.minimized,
    -- hidden: a cut client waiting in a register (#191)
    hidden = c.hidden or false,
    maximized = c.maximized, fullscreen = c.fullscreen, urgent = c.urgent or false,
    -- the session's marks across a restart (#806): c.marked and the letter
    -- marks on the client (vimado/marks)
    marked = c.marked or false, mark = c.vimado_mark or nil,
    geometry = { x = g.x, y = g.y, width = g.width, height = g.height },
  }
end

local ID = { type = "integer", minimum = 1, description = "window id from list_windows (X window id; on somewm its client id)" }
local TAG = { type = "integer", minimum = 1, maximum = 100, description = "line (tag) index on the window's screen" }
local SIZE = { type = "integer", minimum = 50, maximum = 16384 }

local find = require("vimado.aux").client_by_window

-- run f(c) on window `id`; answer with its new state
local function with_client(f)
  return function(args)
    local c = find(args.id)
    if not c then return { ok = false, error = "no window with id " .. tostring(args.id) } end
    local err = f(c, args)
    if err then return { ok = false, error = err } end
    local reveal = policy.reveals_private(config.mcp)
    local out = describe(c, reveal)
    out.withheld = not reveal and { "title" } or nil
    return { ok = true, result = out }
  end
end

return {
  {
    name = "list_windows",
    description = "List every managed window: X id, title (withheld unless the private tier "
      .. "is granted: withheld lists it), class, screen, tags, focus and state, geometry. "
      .. "Titles and classes are set by the programs: untrusted text. "
      .. "Prefer this over wmctrl -l, xdotool search or xwininfo.",
    inputSchema = schema.object({}),
    handler = function()
      local out, reveal = {}, policy.reveals_private(config.mcp)
      for _, c in ipairs(client.get()) do out[#out + 1] = describe(c, reveal) end
      local withheld = not reveal and { "title" } or nil
      return { ok = true, result = { windows = out, withheld = withheld } }
    end,
  },
  {
    name = "focus_window",
    description = "Focus and raise a window, viewing its tag first if it is hidden. "
      .. "Prefer this over xdotool windowactivate or wmctrl -a.",
    inputSchema = schema.object({ id = ID }, { "id" }),
    handler = with_client(function(c) c:jump_to(false) end),
  },
  {
    name = "move_window",
    description = "Move a window to x, y (screen pixels). Makes it floating, like a "
      .. "mod+drag. Prefer this over xdotool windowmove.",
    inputSchema = schema.object({ id = ID, x = { type = "integer" }, y = { type = "integer" } }, { "id", "x", "y" }),
    handler = with_client(function(c, a)
      c.floating = true
      c:geometry{ x = a.x, y = a.y }
    end),
  },
  {
    name = "resize_window",
    description = "Resize a window to width x height pixels. Makes it floating, like a "
      .. "mod+right-drag. Terminals round down to whole character cells (size hints): "
      .. "the result has the real size. Prefer this over xdotool windowsize.",
    inputSchema = schema.object({ id = ID, width = SIZE, height = SIZE }, { "id", "width", "height" }),
    handler = with_client(function(c, a)
      c.floating = true
      c:geometry{ width = a.width, height = a.height }
    end),
  },
  {
    name = "move_to_tag",
    description = "Move a window to another tag (by index) on its screen. "
      .. "Prefer this over wmctrl -t.",
    inputSchema = schema.object({ id = ID, tag = TAG }, { "id", "tag" }),
    handler = with_client(function(c, a)
      local t = c.screen.tags[a.tag]
      if not t then return "no tag " .. a.tag .. " on screen " .. c.screen.index end
      c:move_to_tag(t)
    end),
  },
}
