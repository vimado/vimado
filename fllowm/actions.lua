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
  elseif (params.class or params.name) then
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
  else
    local tbl_26_ = {}
    local i_27_ = 0
    for _, c in ipairs(client.get()) do
      local val_28_ = c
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
local function _9_(params)
  for _, c in ipairs(find_clients(params)) do
    c:kill()
  end
  return nil
end
local function _10_(params)
  local cs = find_clients(params)
  local c1 = cs[1]
  if c1 then
    client.focus = c1
    return c1:raise()
  else
    return nil
  end
end
local function _12_(params)
  for _, c in ipairs(find_clients(params)) do
    c.minimized = true
  end
  return nil
end
local function _13_(params)
  for _, c in ipairs(find_clients(params)) do
    c.minimized = false
  end
  return nil
end
local function _14_(params)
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
local function _16_(params)
  local _17_
  if params.layout then
    _17_ = resolve_layout(params.layout)
  else
    _17_ = awful.layout.suit.tile
  end
  return awful.tag.add(params.name, {screen = awful.screen.focused(), layout = _17_})
end
local function _19_(params)
  local t = find_tag((params.name or params.index))
  if t then
    return awful.tag.delete(t)
  else
    return nil
  end
end
local function _21_(params)
  local t = find_tag((params.name or params.index))
  if t then
    return awful.tag.viewonly(t)
  else
    return nil
  end
end
local function _23_(params)
  if params.cmd then
    return awful.spawn(params.cmd)
  else
    return nil
  end
end
local function _25_(_)
  return awesome.restart()
end
local function _26_(params)
  local t = find_tag(params.tag)
  if (t and params.layout) then
    return awful.layout.set(resolve_layout(params.layout), t)
  else
    return nil
  end
end
local function _28_(params)
  if (params.key and (params.value ~= nil)) then
    beautiful[params.key] = params.value
    return nil
  else
    return nil
  end
end
M.registry = {{name = "close_client", description = "Close matching client(s)", params = {"window", "class", "name"}, execute = _9_}, {name = "focus_client", description = "Focus a client", params = {"window", "class", "name"}, execute = _10_}, {name = "minimize_client", description = "Minimize client(s)", params = {"window", "class", "name"}, execute = _12_}, {name = "unminimize_client", description = "Restore (unminimize) minimized client(s). Use window/class/name to match; omit all to restore every minimized client", params = {"window", "class", "name"}, execute = _13_}, {name = "move_client_to_tag", description = "Move a client to a tag. window/class/name match the client; tag is the destination tag name or index number", params = {"window", "class", "name", "tag"}, execute = _14_}, {name = "create_tag", description = "Create a new tag", params = {"name", "layout"}, execute = _16_}, {name = "delete_tag", description = "Delete a tag", params = {"name", "index"}, execute = _19_}, {name = "focus_tag", description = "Switch to a tag", params = {"name", "index"}, execute = _21_}, {name = "spawn", description = "Spawn a program", params = {"cmd"}, execute = _23_}, {name = "restart_awesome", description = "Restart AwesomeWM", params = {}, execute = _25_}, {name = "set_layout", description = "Set a tag's layout", params = {"tag", "layout"}, execute = _26_}, {name = "set_beautiful", description = "Change a theme property at runtime (does not persist across restarts). key is the beautiful property name (e.g. border_color, border_width, bg_normal, fg_focus); value is the new value (e.g. #ff0000)", params = {"key", "value"}, execute = _28_}}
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
