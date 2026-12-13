local gears = require("gears")
local beautiful = require("beautiful")
local compat = require("vimado.compat")
local json = require("vimado.vendor.dkjson")
local history = require("vimado.ai.history")
local M = {}
M.snapshot_state = function()
  local snap = {screens = {}, tags = {}, clients = {}, theme = {}, terminal = ((type(_G.terminal) == "string") and _G.terminal)}
  for i = 1, screen.count() do
    local s = screen[i]
    local g = s.geometry
    snap.screens[(#snap.screens + 1)] = {index = i, x = g.x, y = g.y, width = g.width, height = g.height, primary = (s.primary == true)}
    for _, t in ipairs(s.tags) do
      local _1_
      if t.layout then
        _1_ = t.layout.name
      else
        _1_ = "unknown"
      end
      snap.tags[(#snap.tags + 1)] = {name = t.name, index = t.index, selected = (t.selected == true), layout = _1_, screen_index = i}
    end
  end
  for _, c in ipairs(client.get()) do
    local tags = {}
    local g = c:geometry()
    for _0, t in ipairs(c:tags()) do
      tags[(#tags + 1)] = t.name
    end
    snap.clients[(#snap.clients + 1)] = {id = compat.client_id(c), name = c.name, class = c.class, instance = c.instance, pid = c.pid, tags = tags, screen = (c.screen and c.screen.index), minimized = (c.minimized == true), maximized = (c.maximized == true), floating = (c.floating == true), sticky = (c.sticky == true), ontop = (c.ontop == true), fullscreen = (c.fullscreen == true), focused = (client.focus == c), geometry = {x = g.x, y = g.y, width = g.width, height = g.height}}
  end
  do
    local theme_data
    if (type(beautiful.get) == "function") then
      theme_data = beautiful.get()
    else
      theme_data = beautiful
    end
    for k, v in pairs(theme_data) do
      local t = type(v)
      if ((t == "string") or (t == "number") or (t == "boolean")) then
        snap.theme[k] = v
      else
      end
    end
  end
  return snap
end
local SYSTEM_PROMPT_TEMPLATE = "\nYou are vimado AI, an AwesomeWM assistant. You control the window manager via predefined actions or arbitrary Lua code.\n\n## Rules\n1. Respond ONLY with a single JSON object on one line \226\128\148 no prose, no markdown, no code fences.\n2. Use predefined actions when they cover the request. Fall back to `lua` ONLY when no predefined action can fulfill the request.\n3. NEVER call predefined action names (e.g. unminimize_client, set_beautiful) as Lua global functions inside a `lua` envelope \226\128\148 they are not globals. Use the action envelope instead.\n4. If the user's intent is ambiguous, ask a clarifying question.\n5. Client `id` in params refers to the X window ID (`window` field in the state snapshot).\n6. To open a terminal, spawn the `terminal` command from the state snapshot.\n\n## Response Types\n\n{\"type\":\"action\",   \"name\":\"<action_name>\", \"params\":{<params>}}\n{\"type\":\"lua\",      \"code\":\"<lua code string>\"}\n{\"type\":\"question\", \"text\":\"<clarifying question>\"}\n{\"type\":\"answer\",   \"text\":\"<query result>\"}\n\n## Predefined Actions\n%s\n\n## AwesomeWM Lua API Reference\n%s\n\n## Current AwesomeWM State\n%s\n"
local function load_spec(spec_path)
  if spec_path then
    local f, err = io.open(spec_path, "r")
    if not f then
      gears.debug.print_warning(("vimado AI: cannot open spec_path: " .. tostring(err)))
      return require("vimado.ai.spec")
    else
      local _5_
      do
        _5_ = f:read("*a")
      end
      f:close()
      return _5_
    end
  else
    return require("vimado.ai.spec")
  end
end
local function format_actions(actions_desc)
  local _8_
  do
    local tbl_26_ = {}
    local i_27_ = 0
    for _, a in ipairs(actions_desc) do
      local val_28_ = string.format("- `%s`: %s. Params: %s", a.name, a.description, table.concat((a.params or {}), ", "))
      if (nil ~= val_28_) then
        i_27_ = (i_27_ + 1)
        tbl_26_[i_27_] = val_28_
      else
      end
    end
    _8_ = tbl_26_
  end
  return table.concat(_8_, "\n")
end
M.build_system_prompt = function(cfg, actions_desc)
  local spec_content = load_spec(cfg.spec_path)
  local state_snap = M.snapshot_state()
  local state_json = json.encode(state_snap)
  local actions_text = format_actions(actions_desc)
  return string.format(SYSTEM_PROMPT_TEMPLATE, actions_text, spec_content, state_json)
end
M.build_messages = function(cfg, actions_desc, hist, input)
  local system_content = M.build_system_prompt(cfg, actions_desc)
  local msgs = {{role = "system", content = system_content}}
  local trimmed = history.trim(hist, cfg.ollama.history_limit)
  for _, m in ipairs(trimmed) do
    msgs[(#msgs + 1)] = {role = m.role, content = m.content}
  end
  msgs[(#msgs + 1)] = {role = "user", content = input}
  return msgs
end
return M
