-- vimado/ai/context.lua — the live window manager state the model sees, and the
-- messages built on it (vimado/ai/sysprompt.lua). Runtime.
local gears = require("gears")
local beautiful = require("beautiful")
local compat = require("vimado.compat")
local sysprompt = require("vimado.ai.sysprompt")

local M = {}

local function box(g) return { x = g.x, y = g.y, width = g.width, height = g.height } end

local function client_state(c)
  local tags = {}
  for i, t in ipairs(c:tags()) do tags[i] = t.name end
  return {
    id = compat.client_id(c), name = c.name, class = c.class, instance = c.instance,
    pid = c.pid, tags = tags, screen = c.screen and c.screen.index,
    minimized = c.minimized == true, maximized = c.maximized == true,
    floating = c.floating == true, sticky = c.sticky == true,
    ontop = c.ontop == true, fullscreen = c.fullscreen == true,
    focused = client.focus == c, geometry = box(c:geometry()),
  }
end

-- the theme's plain values: JSON has no functions, surfaces or tables of them
local function theme_state()
  local data = type(beautiful.get) == "function" and beautiful.get() or beautiful
  local out = {}
  for k, v in pairs(data) do
    local t = type(v)
    if t == "string" or t == "number" or t == "boolean" then out[k] = v end
  end
  return out
end

function M.snapshot_state()
  local terminal = rawget(_G, "terminal")
  local snap = { screens = {}, tags = {}, clients = {}, theme = theme_state(),
    -- rc.lua convention; lets the LLM spawn the user's terminal
    terminal = type(terminal) == "string" and terminal }
  for i = 1, screen.count() do
    local s = screen[i]
    local entry = box(s.geometry)
    entry.index, entry.primary = i, s.primary == true
    snap.screens[i] = entry
    for _, t in ipairs(s.tags) do
      snap.tags[#snap.tags + 1] = { name = t.name, index = t.index, selected = t.selected == true,
        layout = t.layout and t.layout.name or "unknown", screen_index = i }
    end
  end
  for i, c in ipairs(client.get()) do snap.clients[i] = client_state(c) end
  return snap
end

-- the API reference: the user's `spec_path`, else the bundled one
local function load_spec(path)
  if path then
    local f, err = io.open(path, "r")
    if f then
      local text = f:read("*a")
      f:close()
      return text
    end
    gears.debug.print_warning("vimado AI: cannot open spec_path: " .. tostring(err))
  end
  return require("vimado.ai.spec")
end

function M.build_system_prompt(cfg, actions)
  return sysprompt.build(actions, load_spec(cfg.spec_path), M.snapshot_state())
end

function M.build_messages(cfg, actions, hist, input)
  return sysprompt.messages(M.build_system_prompt(cfg, actions), hist, cfg.ollama.history_limit, input)
end

return M
