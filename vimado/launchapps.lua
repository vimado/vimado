-- vimado/launchapps.lua — the launch substate's runtime (#265): resolve each
-- role (vimado/launchroles.lua) against the user's mimeapps.list files and the
-- scanned apps (vimado/appscan.lua), relabel the substate's keys with the app
-- names, start a role's app. The files are read when normal mode opens, not
-- per key press. The roles carry the user's `launch` knob (#266); a desktop
-- ID it names that isn't installed warns once the first app scan lands.
-- Runtime: requires awful, vimado.compat.
local mimeapps = require("vimado.mimeapps")
local T = require("vimado.skin").t
local roles = require("vimado.launchroles")

local M = {}

local leaves  -- letter -> the substate's entries for it (shared.launch)

local function list() return roles.roles(require("vimado.config").launch) end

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
  for _, role in ipairs(list()) do
    local label = roles.label(role, roles.resolve(role, ctx))
    for _, e in ipairs(leaves[role.key] or {}) do e.label = label end
  end
end

local function toast(text)
  local compat = require("vimado.compat")
  compat.notify{ title = T("t_launch"), text = text }
end

-- the `launch` knob's desktop IDs that aren't installed (or hide): settings
-- can't tell, the app list is scanned at runtime
local function warn_missing()
  local ids, ctx = {}, context()
  for _, role in ipairs(list()) do
    local src = role.from[1]
    if src[1] == "desktop" and roles.resolve(role, ctx).missing then
      ids[#ids + 1] = ("s %s: %s"):format(role.key, src[2])
    end
  end
  if #ids == 0 then return end
  local text = T("launch_missing"):format(table.concat(ids, ", "))
  io.stderr:write("vimado: launch: " .. text .. "\n")
  toast(text)
end

-- the substate's entries (shared.launch, vimado/modes/normal/launch.lua):
-- labelled now, again once the app scan lands and on each normal mode entry
function M.bind(l)
  leaves = l
  M.relabel()
  local first = true
  require("vimado.appscan").refresh(function()
    M.relabel()
    if first then first = false; warn_missing() end
  end)
  awesome.connect_signal("vimado::modal", function(event, info)
    if event == "enter" and info and info.mode == "normal" then M.relabel() end
  end)
end

-- start role `key`'s app. opts (vimado/launcher.open's, for the insert keys'
-- placement): on_spawn(pid, snid) once spawned, on_cancel() when nothing ran
-- (no app for the role: a toast says why; a failed spawn).
function M.start(key, opts)
  opts = opts or {}
  local role = roles.by_key(list())[key]
  local r = role and roles.resolve(role, context()) or { missing = T("launch_no_role"):format(tostring(key)) }
  local pid, snid
  if r.missing then
    toast(("%s: %s"):format(role and role.name or key, r.missing))
  elseif r.app then
    pid, snid = require("vimado.appscan").launch(r.app)
  elseif key == "t" and role.name == "terminal" and r.cmd == require("vimado.config").terminal then
    pid, snid = require("vimado.spawn").terminal()
  else
    pid, snid = require("vimado.spawn").spawn(r.cmd, r.shell)
  end
  if type(pid) ~= "number" then
    if not r.missing then toast(T("launch_failed"):format(role.name or key, r.name, tostring(pid))) end
    if opts.on_cancel then opts.on_cancel() end
    return
  end
  if opts.on_spawn then opts.on_spawn(pid, snid) end
end

return M
