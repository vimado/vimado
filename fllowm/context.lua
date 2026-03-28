-- fllowm/context.lua
local gears    = require("gears")
local beautiful = require("beautiful")
local json    = require("dkjson")
local history = require("fllowm.history")

local M = {}

-- Serialize live AwesomeWM state into a plain Lua table (all values are scalars).
function M.snapshot_state()
  local snap = { screens = {}, tags = {}, clients = {}, theme = {} }

  -- Screens
  for i = 1, screen.count() do
    local s = screen[i]
    local g = s.geometry
    snap.screens[#snap.screens + 1] = {
      index   = i,
      x       = g.x,
      y       = g.y,
      width   = g.width,
      height  = g.height,
      primary = (s.primary == true),
    }
    -- Tags on this screen
    for _, t in ipairs(s.tags) do
      snap.tags[#snap.tags + 1] = {
        name         = t.name,
        index        = t.index,
        selected     = t.selected == true,
        layout       = t.layout and t.layout.name or "unknown",
        screen_index = i,
      }
    end
  end

  -- Clients
  for _, c in ipairs(client.get()) do
    local tags = {}
    for _, t in ipairs(c:tags()) do tags[#tags + 1] = t.name end
    local g = c:geometry()
    snap.clients[#snap.clients + 1] = {
      id         = c.window,   -- X window ID, canonical identifier
      name       = c.name,
      class      = c.class,
      instance   = c.instance,
      pid        = c.pid,
      tags       = tags,
      screen     = c.screen and c.screen.index or nil,
      minimized  = c.minimized  == true,
      maximized  = c.maximized  == true,
      floating   = c.floating   == true,
      sticky     = c.sticky     == true,
      ontop      = c.ontop      == true,
      fullscreen = c.fullscreen == true,
      focused    = (client.focus == c),
      geometry   = { x = g.x, y = g.y, width = g.width, height = g.height },
    }
  end

  -- Theme: only serializable scalar values
  local theme_data = type(beautiful.get) == "function" and beautiful.get() or beautiful
  for k, v in pairs(theme_data) do
    local t = type(v)
    if t == "string" or t == "number" or t == "boolean" then
      snap.theme[k] = v
    end
    -- silently skip functions, userdata (cairo surfaces), tables
  end

  return snap
end

local SYSTEM_PROMPT_TEMPLATE = [[
You are fllowm, an AwesomeWM assistant. You control the window manager via predefined actions or arbitrary Lua code.

## Rules
1. Respond ONLY with a single JSON object on one line — no prose, no markdown, no code fences.
2. Use predefined actions when they cover the request. Fall back to `lua` only when they don't.
3. If the user's intent is ambiguous, ask a clarifying question.
4. Client `id` in params refers to the X window ID (`window` field in the state snapshot).

## Response Types

{"type":"action",   "name":"<action_name>", "params":{<params>}}
{"type":"lua",      "code":"<lua code string>"}
{"type":"question", "text":"<clarifying question>"}
{"type":"answer",   "text":"<query result>"}

## Predefined Actions
%s

## AwesomeWM Lua API Reference
%s

## Current AwesomeWM State
%s
]]

-- Load the spec content (bundled or user-provided).
local function load_spec(spec_path)
  if spec_path then
    local f, err = io.open(spec_path, "r")
    if not f then
      gears.debug.print_warning("fllowm: cannot open spec_path: " .. tostring(err))
      return require("fllowm.spec")
    end
    local content = f:read("*a")
    f:close()
    return content
  end
  return require("fllowm.spec")
end

-- Format actions table as a compact list.
local function format_actions(actions_desc)
  local lines = {}
  for _, a in ipairs(actions_desc) do
    lines[#lines + 1] = string.format("- `%s`: %s. Params: %s",
      a.name, a.description, table.concat(a.params or {}, ", "))
  end
  return table.concat(lines, "\n")
end

-- Build the system prompt string.
function M.build_system_prompt(cfg, actions_desc)
  local spec_content = load_spec(cfg.spec_path)
  local state_snap   = M.snapshot_state()
  local state_json   = json.encode(state_snap)
  local actions_text = format_actions(actions_desc)
  return string.format(SYSTEM_PROMPT_TEMPLATE, actions_text, spec_content, state_json)
end

-- Build the full messages array for Ollama /api/chat.
-- Returns: { {role="system", content=...}, ...history..., {role="user", content=input} }
function M.build_messages(cfg, actions_desc, hist, input)
  local system_content = M.build_system_prompt(cfg, actions_desc)
  local msgs = { { role = "system", content = system_content } }

  -- Append trimmed history
  local trimmed = history.trim(hist, cfg.ollama.history_limit)
  for _, m in ipairs(trimmed) do
    msgs[#msgs + 1] = { role = m.role, content = m.content }
  end

  -- Append current user input
  msgs[#msgs + 1] = { role = "user", content = input }
  return msgs
end

return M
