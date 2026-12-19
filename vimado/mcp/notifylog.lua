-- vimado/mcp/notifylog.lua — feed vimado.mcp.notifyring from naughty: every
-- notification shown (vimado's own and D-Bus ones, which go through
-- naughty.notify too) and how it closed. install() runs early in vimado.setup,
-- only with config.mcp. Runtime module: nothing hooked at require time.
-- somewm has no naughty.notify: there naughty's "added" signal and each
-- object's "destroyed" feed the ring instead (#398); on awesome-git too, whose
-- D-Bus toasts skip naughty.notify (#587).
local notifyring = require("vimado.mcp.notifyring")
local policy = require("vimado.mcp.policy")

local M = {}

local installed = false
-- id -> the notification object naughty returned; weak, so a destroyed one
-- goes once naughty lets go of it
local live = setmetatable({}, { __mode = "v" })

-- D-Bus urgency hint (a byte, as a one-char string) -> preset name
local URGENCY = { ["\0"] = "low", ["\1"] = "normal", ["\2"] = "critical" }

-- naughty's D-Bus side hands notify a gtable.join copy of the preset, so only
-- its urgency hint names it (somewm's also sets args.urgency, its hint a
-- number); vimado's own callers pass the preset table itself
local function preset_name(presets, a)
  if presets[a.urgency] then return a.urgency end
  local hints = a.freedesktop_hints
  local by_urgency = hints and URGENCY[hints.urgency]
  if by_urgency then return by_urgency end
  local p = a.preset
  if p == nil then return "normal" end
  for name, v in pairs(presets) do
    if v == p then return name end
  end
  return "custom"
end

-- 4.3 actions: { name = callback }; somewm's: a list of naughty.action
local function action_names(actions)
  if type(actions) ~= "table" then return nil end
  local out = {}
  for name, a in pairs(actions) do
    out[#out + 1] = tostring(type(a) == "table" and a.name or name)
  end
  table.sort(out)
  return out
end

-- somewm and git: "added" fires once a notification is registered (a suspended one
-- on resume), before its timeout is armed
local function hook_objects(naughty, ring)
  naughty.connect_signal("added", function(n, args)
    local a, id = args or {}, n.id
    live[id] = n
    n:connect_signal("destroyed", function(_, reason)
      if live[id] == n then live[id] = nil end
      ring:closed(id, reason)
    end)
    local app = n.app_name
    ring:record{ id = id, app = a.appname or (app ~= "" and app or nil), title = n.title, text = n.message,
      preset = preset_name(naughty.config.presets, a), actions = action_names(n.actions),
      icon = n.icon ~= nil,
      timeout = n.timeout or (n.preset and n.preset.timeout) or naughty.config.defaults.timeout,
      screen = n.screen and n.screen.index, time = os.time() }
  end)
end

-- allow: the validated mcp.allow. Bodies can hold login codes: don't keep them
-- in memory when no tool may serve them.
function M.install(allow)
  if installed or not policy.allowed_set(allow).list_notifications then return end
  installed = true
  local naughty = require("naughty")
  local ring = notifyring.default
  local compat = require("vimado.compat")
  if compat.somewm or compat.git then return hook_objects(naughty, ring) end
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
    -- nil with no screen; while suspended naughty returns it hidden, and
    -- shows it on resume
    if n and n.id then
      id = n.id
      live[id] = n
      ring:record{ id = n.id, app = a.appname, title = a.title, text = a.text,
        preset = preset_name(naughty.config.presets, a), actions = action_names(a.actions),
        icon = a.icon ~= nil, timeout = n.timeout,
        screen = n.screen and n.screen.index, time = os.time() }
    end
    return n
  end
end

-- whether notification `id` is on screen now: naughty hides a suspended,
-- destroyed or replaced one. Not naughty.getById: 4.3's walks the suspended
-- list as a screen table and throws while any notification is suspended.
-- somewm drops a destroyed one from `live`; a suspended one is hidden.
function M.shown(id)
  local n = live[id]
  if n ~= nil and require("vimado.compat").objects() then return not n.suspended end
  return n ~= nil and type(n.box) == "table" and n.box.visible == true
end

return M
