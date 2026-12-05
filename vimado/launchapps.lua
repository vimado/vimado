-- vimado/launchapps.lua — the launch substate's runtime (#265): resolve each
-- role (vimado/launchroles.lua) against the user's mimeapps.list files and the
-- scanned apps (vimado/appscan.lua), relabel the substate's keys with the app
-- names, start a role's app. The files are read when normal mode opens, not
-- per key press. Runtime: requires awful, naughty.
local mimeapps = require("vimado.mimeapps")
local roles = require("vimado.launchroles")

local M = {}

local leaves  -- letter -> the substate's entries for it (shared.launch)

local function read(path)
  local f = io.open(path)
  if not f then return nil end
  local text = f:read("a")
  f:close()
  return text
end

local function context()
  local lists = {}
  for _, p in ipairs(mimeapps.paths(os.getenv)) do
    local text = read(p)
    if text then lists[#lists + 1] = mimeapps.parse(text) end
  end
  local by_id = {}
  for _, a in ipairs(require("vimado.appscan").get()) do
    if a.id then by_id[a.id] = a end
  end
  return { config = require("vimado.config"), env = os.getenv, lists = lists,
           app = function(id) return by_id[id] end }
end

-- every role's keyhint label from a fresh resolve
function M.relabel()
  if not leaves then return end
  local ctx = context()
  for _, role in ipairs(roles.ROLES) do
    local label = roles.label(role, roles.resolve(role, ctx))
    for _, e in ipairs(leaves[role.key] or {}) do e.label = label end
  end
end

-- the substate's entries (shared.launch, vimado/modes/normal/launch.lua):
-- labelled now, again once the app scan lands and on each normal mode entry
function M.bind(l)
  leaves = l
  M.relabel()
  require("vimado.appscan").refresh(function() M.relabel() end)
  awesome.connect_signal("vimado::modal", function(event, info)
    if event == "enter" and info and info.mode == "normal" then M.relabel() end
  end)
end

local function toast(text)
  local naughty = require("naughty")
  naughty.notify{ title = "launch", text = text }
end

-- start role `key`'s app. opts (vimado/launcher.open's, for the insert keys'
-- placement): on_spawn(pid, snid) once spawned, on_cancel() when nothing ran
-- (no app for the role: a toast says why; a failed spawn).
function M.start(key, opts)
  opts = opts or {}
  local role = roles.by_key()[key]
  local r = role and roles.resolve(role, context()) or { missing = "no role on " .. tostring(key) }
  local pid, snid
  if r.missing then
    toast(("%s: %s"):format(role and role.name or key, r.missing))
  elseif r.app then
    pid, snid = require("vimado.appscan").launch(r.app)
  else
    pid, snid = require("vimado.spawn").spawn(r.cmd)
  end
  if type(pid) ~= "number" then
    if not r.missing then toast(("%s: %s failed: %s"):format(role.name, r.name, tostring(pid))) end
    if opts.on_cancel then opts.on_cancel() end
    return
  end
  if opts.on_spawn then opts.on_spawn(pid, snid) end
end

return M
