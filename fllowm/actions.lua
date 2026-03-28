-- fllowm/actions.lua
local M = {}

-- Resolve the first client matching params.window (X id), params.class, or params.name.
-- Returns: matching clients as an array (may be multiple for class/name match).
local function find_clients(params)
  local result = {}
  for _, c in ipairs(client.get()) do
    if params.window and c.window == params.window then
      return { c }  -- window id is unique
    elseif params.class and c.class == params.class then
      result[#result + 1] = c
    elseif params.name and c.name == params.name then
      result[#result + 1] = c
    end
  end
  return result
end

-- Resolve a tag on the focused screen by name or index.
local function find_tag(name_or_index)
  local s = awful.screen.focused()
  if type(name_or_index) == "number" then
    return s.tags[name_or_index]
  end
  -- Try name
  local t = awful.tag.find_by_name(s, tostring(name_or_index))
  if t then return t end
  -- Try numeric string as index
  local idx = tonumber(name_or_index)
  if idx then return s.tags[idx] end
  return nil
end

-- Layout name → layout object
local function resolve_layout(name)
  local suit = awful.layout.suit
  local map = {
    tile     = suit.tile,
    floating = suit.floating,
    max      = suit.max,
    spiral   = suit.spiral,
    fair     = suit.fair,
  }
  return map[name:lower()] or suit.tile
end

M.registry = {
  {
    name        = "close_client",
    description = "Close matching client(s)",
    params      = { "window", "class", "name" },
    execute     = function(params)
      for _, c in ipairs(find_clients(params)) do c:kill() end
    end,
  },
  {
    name        = "focus_client",
    description = "Focus a client",
    params      = { "window", "class", "name" },
    execute     = function(params)
      local cs = find_clients(params)
      if cs[1] then
        client.focus = cs[1]
        cs[1]:raise()
      end
    end,
  },
  {
    name        = "minimize_client",
    description = "Minimize client(s)",
    params      = { "window", "class", "name" },
    execute     = function(params)
      for _, c in ipairs(find_clients(params)) do c.minimized = true end
    end,
  },
  {
    name        = "unminimize_client",
    description = "Restore minimized client(s)",
    params      = { "window", "class", "name" },
    execute     = function(params)
      for _, c in ipairs(find_clients(params)) do c.minimized = false end
    end,
  },
  {
    name        = "move_client_to_tag",
    description = "Move a client to a tag",
    params      = { "window", "class", "name", "tag" },
    execute     = function(params)
      local t = find_tag(params.tag)
      if not t then return end
      for _, c in ipairs(find_clients(params)) do c:move_to_tag(t) end
    end,
  },
  {
    name        = "create_tag",
    description = "Create a new tag",
    params      = { "name", "layout" },
    execute     = function(params)
      awful.tag.add(params.name, {
        screen = awful.screen.focused(),
        layout = params.layout and resolve_layout(params.layout) or awful.layout.suit.tile,
      })
    end,
  },
  {
    name        = "delete_tag",
    description = "Delete a tag",
    params      = { "name", "index" },
    execute     = function(params)
      local t = find_tag(params.name or params.index)
      if t then awful.tag.delete(t) end
    end,
  },
  {
    name        = "focus_tag",
    description = "Switch to a tag",
    params      = { "name", "index" },
    execute     = function(params)
      local t = find_tag(params.name or params.index)
      if t then awful.tag.viewonly(t) end
    end,
  },
  {
    name        = "spawn",
    description = "Spawn a program",
    params      = { "cmd" },
    execute     = function(params)
      if params.cmd then awful.spawn(params.cmd) end
    end,
  },
  {
    name        = "restart_awesome",
    description = "Restart AwesomeWM",
    params      = {},
    execute     = function(_)
      awesome.restart()
    end,
  },
  {
    name        = "set_layout",
    description = "Set a tag's layout",
    params      = { "tag", "layout" },
    execute     = function(params)
      local t = find_tag(params.tag)
      if t and params.layout then
        awful.layout.set(resolve_layout(params.layout), t)
      end
    end,
  },
  {
    name        = "set_beautiful",
    description = "Change a theme property at runtime (does not persist across restarts)",
    params      = { "key", "value" },
    execute     = function(params)
      if params.key and params.value ~= nil then
        beautiful[params.key] = params.value
      end
    end,
  },
}

-- Build the actions description table for context.lua (name, description, params).
function M.descriptions()
  local desc = {}
  for _, a in ipairs(M.registry) do
    desc[#desc + 1] = { name = a.name, description = a.description, params = a.params }
  end
  return desc
end

-- Find an action by name.
function M.find(name)
  for _, a in ipairs(M.registry) do
    if a.name == name then return a end
  end
  return nil
end

return M
