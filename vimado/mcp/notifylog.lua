-- vimado/mcp/notifylog.lua — feed vimado.mcp.notifyring from naughty: every
-- notification shown (vimado's own and D-Bus ones, which go through
-- naughty.notify too) and how it closed. install() runs early in vimado.setup,
-- only with config.mcp. Runtime module: nothing hooked at require time.
local notifyring = require("vimado.mcp.notifyring")

local M = {}

local installed = false

-- args.preset is one of naughty.config.presets' tables (D-Bus maps urgency
-- to low/critical); vimado.notifications recolours them in place, so identity holds
local function preset_name(presets, p)
  if p == nil then return "normal" end
  for name, v in pairs(presets) do
    if v == p then return name end
  end
  return "custom"
end

-- 4.3 actions: { name = callback }
local function action_names(actions)
  if type(actions) ~= "table" then return nil end
  local out = {}
  for name in pairs(actions) do out[#out + 1] = tostring(name) end
  table.sort(out)
  return out
end

function M.install()
  if installed then return end
  installed = true
  local naughty = require("naughty")
  local ring = notifyring.default
  -- wrap, don't replace; a copy of args, so the caller's destroy stays its own
  local notify = naughty.notify
  naughty.notify = function(args)
    local a, id = {}, nil
    for k, v in pairs(args or {}) do a[k] = v end
    local destroy = a.destroy
    a.destroy = function(reason, ...)
      if id then ring:closed(id, reason) end
      if destroy then return destroy(reason, ...) end
    end
    local n = notify(a)
    if n and n.id then  -- nil when suspended or no screen
      id = n.id
      ring:record{ id = n.id, app = a.appname, title = a.title, text = a.text,
        preset = preset_name(naughty.config.presets, a.preset), actions = action_names(a.actions),
        icon = a.icon ~= nil, timeout = n.timeout,
        screen = n.screen and n.screen.index, time = os.time() }
    end
    return n
  end
end

return M
