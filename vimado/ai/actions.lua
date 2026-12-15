-- vimado/ai/actions.lua — the predefined actions the LLM may ask for (docs/ai.md).
-- An entry's name, description and params go into the system prompt; execute
-- raises a plain message when it can't do the job. Runtime.
local awful = require("awful")
local beautiful = require("beautiful")
local compat = require("vimado.compat")
local rules = require("vimado.ai.actionrules")

local M = {}

local CLIENT = { "window", "class", "name" }

local function clients_of(params, all_ok)
  return rules.require_clients(client.get(), params, compat.client_id, all_ok)
end

-- a line by its number or name; a name that is no line's may be a number in a string
local function tag_of(name_or_index)
  local s = awful.screen.focused()
  local t
  if type(name_or_index) == "number" then
    t = s.tags[name_or_index]
  else
    t = awful.tag.find_by_name(s, tostring(name_or_index))
    local index = not t and tonumber(name_or_index)
    if index then t = s.tags[index] end
  end
  return t or error("no such tag: " .. tostring(name_or_index), 0)
end

-- fail fast: a typo must not silently become tile
local function layout_of(name)
  local suit = awful.layout.suit
  local layouts = {
    tile = suit.tile, tileleft = suit.tile.left, tilebottom = suit.tile.bottom,
    floating = suit.floating, max = suit.max,
    spiral = suit.spiral, dwindle = suit.spiral.dwindle,
    fair = suit.fair, fairh = suit.fair.horizontal,
    bsp = require("vimado.layouts.bsp"),
  }
  return layouts[tostring(name):lower()] or error("unknown layout: " .. tostring(name), 0)
end

-- borders are copied onto clients only on focus/manage signals: re-apply them,
-- or the change looks ignored
local function reapply_borders()
  for _, c in ipairs(client.get()) do
    if beautiful.border_width then c.border_width = beautiful.border_width end
    local color = beautiful.border_normal
    if client.focus == c then color = beautiful.border_focus end
    if color then c.border_color = color end
  end
end

M.registry = {
  { name = "close_client", description = "Close matching client(s)", params = CLIENT,
    execute = function(params)
      -- through the freezer, like ^W c: a frozen client can't answer
      -- WM_DELETE_WINDOW, so thaw it first (#169)
      for _, c in ipairs(clients_of(params)) do require("vimado.freezer").close(c) end
    end },
  { name = "focus_client", description = "Focus a client", params = CLIENT,
    execute = function(params)
      local c = clients_of(params)[1]
      client.focus = c
      c:raise()
    end },
  { name = "minimize_client", description = "Minimize client(s)", params = CLIENT,
    execute = function(params)
      for _, c in ipairs(clients_of(params)) do c.minimized = true end
    end },
  { name = "unminimize_client", params = CLIENT,
    description = "Restore (unminimize) minimized client(s). Use window/class/name to match; "
      .. "omit all to restore every minimized client",
    execute = function(params)
      for _, c in ipairs(clients_of(params, true)) do c.minimized = false end
    end },
  { name = "move_client_to_tag", params = { "window", "class", "name", "tag" },
    description = "Move a client to a tag. window/class/name match the client; "
      .. "tag is the destination tag name or index number",
    execute = function(params)
      local t = tag_of(params.tag)
      for _, c in ipairs(clients_of(params)) do c:move_to_tag(t) end
    end },
  { name = "create_tag", params = { "name", "layout" },
    description = "Create a new line (tag) at the end; name is optional",
    execute = function(params)
      -- through vimado.liner (ADR 0015): it keeps the name (the title would
      -- overwrite t.name), the cap and vimado::lines
      local s = awful.screen.focused()
      local name = params.name
      if name == "" then name = nil end
      local layout = params.layout and layout_of(params.layout) or nil
      local t = require("vimado.liner").insert(s, #s.tags + 1, { name = name, layout = layout })
      return t or error("no line added: max_lines reached", 0)
    end },
  { name = "delete_tag", description = "Delete a line (tag) that holds no window", params = { "name", "index" },
    execute = function(params)
      -- liner.delete refuses a line with windows and the screen's last line
      -- (awful's t:delete deletes that one when it is empty), and signals
      -- vimado::lines
      local t = tag_of(params.name or params.index)
      if not require("vimado.liner").delete(t) then
        error("cannot delete line " .. tostring(t.index) .. ": it holds windows or is the screen's last", 0)
      end
    end },
  { name = "focus_tag", description = "Switch to a tag", params = { "name", "index" },
    execute = function(params) tag_of(params.name or params.index):view_only() end },
  { name = "spawn", description = "Spawn a program", params = { "cmd" },
    execute = function(params)
      if not params.cmd then return end
      -- awful.spawn returns an error string (not a pid) when exec fails
      local r = awful.spawn(params.cmd)
      if type(r) == "string" then error("spawn failed: " .. r, 0) end
    end },
  { name = "restart_awesome", description = "Restart AwesomeWM", params = {},
    execute = function() awesome.restart() end },
  { name = "set_layout", description = "Set a tag's layout", params = { "tag", "layout" },
    execute = function(params)
      if not params.layout then error("no layout specified", 0) end
      awful.layout.set(layout_of(params.layout), tag_of(params.tag))
    end },
  { name = "set_beautiful", params = { "key", "value" },
    description = "Change a theme property at runtime (does not persist across restarts). "
      .. "key is the beautiful property name (e.g. border_color, border_width, bg_normal, fg_focus); "
      .. "value is the new value (e.g. #ff0000)",
    execute = function(params)
      local key, value = params.key, params.value
      if not key or value == nil then return end
      beautiful[key] = rules.coerce(value, beautiful[key])
      if key:match("^border_") then reapply_borders() end
    end },
}

-- what the system prompt lists
function M.descriptions()
  local out = {}
  for i, a in ipairs(M.registry) do
    out[i] = { name = a.name, description = a.description, params = a.params }
  end
  return out
end

function M.find(name)
  for _, a in ipairs(M.registry) do
    if a.name == name then return a end
  end
  return nil
end

return M
