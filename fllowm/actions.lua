local M = {}
local awful = require("awful")
local beautiful = require("beautiful")
local function find_clients(params)
  if params.window then
    local tbl_26_ = {}
    local i_27_ = 0
    for _, c in ipairs(client.get()) do
      local val_28_
      if (c.window == params.window) then
        val_28_ = c
      else
        val_28_ = nil
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    return tbl_26_
  else
    local tbl_26_ = {}
    local i_27_ = 0
    for _, c in ipairs(client.get()) do
      local val_28_
      if (params.class and (c.class == params.class)) then
        val_28_ = c
      elseif (params.name and (c.name == params.name)) then
        val_28_ = c
      else
        val_28_ = nil
      end
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    return tbl_26_
  end
end
local function find_tag(name_or_index)
  local s = awful.screen.focused()
  if (type(name_or_index) == "number") then
    return s.tags[name_or_index]
  else
    local t = awful.tag.find_by_name(s, tostring(name_or_index))
    if t then
      return t
    else
      local idx = tonumber(name_or_index)
      return (idx and s.tags[idx])
    end
  end
end
local function resolve_layout(name)
  local suit = awful.layout.suit
  local layout_map = {tile = suit.tile, floating = suit.floating, max = suit.max, spiral = suit.spiral, fair = suit.fair}
  return (layout_map[name:lower()] or suit.tile)
end
local function _8_(params)
  for _, c in ipairs(find_clients(params)) do
    c:kill()
  end
  return nil
end
local function _9_(params)
  local cs = find_clients(params)
  local c1 = cs[1]
  if c1 then
    client.focus = c1
    return c1:raise()
  else
    return nil
  end
end
local function _11_(params)
  for _, c in ipairs(find_clients(params)) do
    c.minimized = true
  end
  return nil
end
local function _12_(params)
  for _, c in ipairs(find_clients(params)) do
    c.minimized = false
  end
  return nil
end
local function _13_(params)
  local t = find_tag(params.tag)
  if t then
    for _, c in ipairs(find_clients(params)) do
      c:move_to_tag(t)
    end
    return nil
  else
    return nil
  end
end
local function _15_(params)
  local _16_
  if params.layout then
    _16_ = resolve_layout(params.layout)
  else
    _16_ = awful.layout.suit.tile
  end
  return awful.tag.add(params.name, {screen = awful.screen.focused(), layout = _16_})
end
local function _18_(params)
  local t = find_tag((params.name or params.index))
  if t then
    return awful.tag.delete(t)
  else
    return nil
  end
end
local function _20_(params)
  local t = find_tag((params.name or params.index))
  if t then
    return awful.tag.viewonly(t)
  else
    return nil
  end
end
local function _22_(params)
  if params.cmd then
    return awful.spawn(params.cmd)
  else
    return nil
  end
end
local function _24_(_)
  return awesome.restart()
end
local function _25_(params)
  local t = find_tag(params.tag)
  if (t and params.layout) then
    return awful.layout.set(resolve_layout(params.layout), t)
  else
    return nil
  end
end
local function _27_(params)
  if (params.key and (params.value ~= nil)) then
    beautiful[params.key] = params.value
    return nil
  else
    return nil
  end
end
M.registry = {{name = "close_client", description = "Close matching client(s)", params = {"window", "class", "name"}, execute = _8_}, {name = "focus_client", description = "Focus a client", params = {"window", "class", "name"}, execute = _9_}, {name = "minimize_client", description = "Minimize client(s)", params = {"window", "class", "name"}, execute = _11_}, {name = "unminimize_client", description = "Restore minimized client(s)", params = {"window", "class", "name"}, execute = _12_}, {name = "move_client_to_tag", description = "Move a client to a tag", params = {"window", "class", "name", "tag"}, execute = _13_}, {name = "create_tag", description = "Create a new tag", params = {"name", "layout"}, execute = _15_}, {name = "delete_tag", description = "Delete a tag", params = {"name", "index"}, execute = _18_}, {name = "focus_tag", description = "Switch to a tag", params = {"name", "index"}, execute = _20_}, {name = "spawn", description = "Spawn a program", params = {"cmd"}, execute = _22_}, {name = "restart_awesome", description = "Restart AwesomeWM", params = {}, execute = _24_}, {name = "set_layout", description = "Set a tag's layout", params = {"tag", "layout"}, execute = _25_}, {name = "set_beautiful", description = "Change a theme property at runtime (does not persist across restarts)", params = {"key", "value"}, execute = _27_}}
M.descriptions = function()
  local tbl_26_ = {}
  local i_27_ = 0
  for _, a in ipairs(M.registry) do
    local val_28_ = {name = a.name, description = a.description, params = a.params}
    if (nil ~= val_28_) then
      i_27_ = (i_27_ + 1)
      tbl_26_[i_27_] = val_28_
    else
    end
  end
  return tbl_26_
end
M.find = function(name)
  local found = nil
  for _, a in ipairs(M.registry) do
    if found then break end
    if (a.name == name) then
      found = a
    else
    end
  end
  return found
end
return M
