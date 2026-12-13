local M = {}
local awful = require("awful")
local beautiful = require("beautiful")
local compat = require("vimado.compat")
local function find_clients(params)
  if params.window then
    local tbl_26_ = {}
    local i_27_ = 0
    for _, c in ipairs(client.get()) do
      local val_28_
      if (compat.client_id(c) == params.window) then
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
      if (params.class and (tostring(c.class):lower() == tostring(params.class):lower())) then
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
local function require_clients(params, all_ok)
  if (not all_ok and not (params.window or params.class or params.name)) then
    error("no client specified: give window, class or name", 0)
  else
  end
  local cs = find_clients(params)
  if (#cs == 0) then
    error(("no matching client (window=" .. tostring(params.window) .. " class=" .. tostring(params.class) .. " name=" .. tostring(params.name) .. ")"), 0)
  else
  end
  return cs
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
local function require_tag(name_or_index)
  return (find_tag(name_or_index) or error(("no such tag: " .. tostring(name_or_index)), 0))
end
local function resolve_layout(name)
  local suit = awful.layout.suit
  local layout_map = {tile = suit.tile, tileleft = suit.tile.left, tilebottom = suit.tile.bottom, floating = suit.floating, max = suit.max, spiral = suit.spiral, dwindle = suit.spiral.dwindle, fair = suit.fair, fairh = suit.fair.horizontal, bsp = require("vimado.layouts.bsp")}
  return (layout_map[tostring(name):lower()] or error(("unknown layout: " .. tostring(name)), 0))
end
local function _11_(params)
  for _, c in ipairs(require_clients(params)) do
    require("vimado.freezer").close(c)
  end
  return nil
end
local function _12_(params)
  local c1 = require_clients(params)[1]
  client.focus = c1
  return c1:raise()
end
local function _13_(params)
  for _, c in ipairs(require_clients(params)) do
    c.minimized = true
  end
  return nil
end
local function _14_(params)
  for _, c in ipairs(require_clients(params, true)) do
    c.minimized = false
  end
  return nil
end
local function _15_(params)
  local t = require_tag(params.tag)
  for _, c in ipairs(require_clients(params)) do
    c:move_to_tag(t)
  end
  return nil
end
local function _16_(params)
  local s = awful.screen.focused()
  local layout
  if params.layout then
    layout = resolve_layout(params.layout)
  else
    layout = nil
  end
  local name
  if (params.name == "") then
    name = nil
  else
    name = params.name
  end
  local t = require("vimado.liner").insert(s, (#s.tags + 1), {name = name, layout = layout})
  if not t then
    error("no line added: max_lines reached", 0)
  else
  end
  return t
end
local function _20_(params)
  local t = require_tag((params.name or params.index))
  if not require("vimado.liner").delete(t) then
    return error(("cannot delete line " .. tostring(t.index) .. ": it holds windows or is the screen's last"), 0)
  else
    return nil
  end
end
local function _22_(params)
  return require_tag((params.name or params.index)):view_only()
end
local function _23_(params)
  if params.cmd then
    local r = awful.spawn(params.cmd)
    if (type(r) == "string") then
      return error(("spawn failed: " .. r), 0)
    else
      return nil
    end
  else
    return nil
  end
end
local function _26_(_)
  return awesome.restart()
end
local function _27_(params)
  if not params.layout then
    error("no layout specified", 0)
  else
  end
  return awful.layout.set(resolve_layout(params.layout), require_tag(params.tag))
end
local function _29_(params)
  if (params.key and (params.value ~= nil)) then
    local key = params.key
    local value
    if (type(beautiful[key]) == "number") then
      value = (tonumber(params.value) or params.value)
    else
      value = params.value
    end
    beautiful[key] = value
    if key:match("^border_") then
      for _, c in ipairs(client.get()) do
        if beautiful.border_width then
          c.border_width = beautiful.border_width
        else
        end
        local col
        if (client.focus == c) then
          col = beautiful.border_focus
        else
          col = beautiful.border_normal
        end
        if col then
          c.border_color = col
        else
        end
      end
      return nil
    else
      return nil
    end
  else
    return nil
  end
end
M.registry = {{name = "close_client", description = "Close matching client(s)", params = {"window", "class", "name"}, execute = _11_}, {name = "focus_client", description = "Focus a client", params = {"window", "class", "name"}, execute = _12_}, {name = "minimize_client", description = "Minimize client(s)", params = {"window", "class", "name"}, execute = _13_}, {name = "unminimize_client", description = "Restore (unminimize) minimized client(s). Use window/class/name to match; omit all to restore every minimized client", params = {"window", "class", "name"}, execute = _14_}, {name = "move_client_to_tag", description = "Move a client to a tag. window/class/name match the client; tag is the destination tag name or index number", params = {"window", "class", "name", "tag"}, execute = _15_}, {name = "create_tag", description = "Create a new line (tag) at the end; name is optional", params = {"name", "layout"}, execute = _16_}, {name = "delete_tag", description = "Delete a line (tag) that holds no window", params = {"name", "index"}, execute = _20_}, {name = "focus_tag", description = "Switch to a tag", params = {"name", "index"}, execute = _22_}, {name = "spawn", description = "Spawn a program", params = {"cmd"}, execute = _23_}, {name = "restart_awesome", description = "Restart AwesomeWM", params = {}, execute = _26_}, {name = "set_layout", description = "Set a tag's layout", params = {"tag", "layout"}, execute = _27_}, {name = "set_beautiful", description = "Change a theme property at runtime (does not persist across restarts). key is the beautiful property name (e.g. border_color, border_width, bg_normal, fg_focus); value is the new value (e.g. #ff0000)", params = {"key", "value"}, execute = _29_}}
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
