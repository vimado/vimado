-- vimado/modes/normal/launch.lua — the launch substate (#265): s then a role
-- letter starts the user's default app for it (vimado/launchroles.lua), with
-- normal routing; s then an insert key (a A I o O) then the letter places
-- it as that key does (vimado/placement.lua). A launch leaves the mode, as
-- the insert keys do. The role leaves are kept in shared.launch (letter ->
-- entries) for vimado/launchapps.lua to relabel with the resolved app names.
-- The letters are the defaults with the user's `launch` knob applied (#266).
-- Pure.
local roles = require("vimado.launchroles")

local M = {}

function M.keys(cmd, shared)
  local list = roles.roles(require("vimado.config").launch)
  local leaves = {}
  local function letters(kind)
    local t = {}
    for _, r in ipairs(list) do
      local key = r.key
      local e = { function() return cmd.launch_role(key, kind) end, exit = true, label = roles.placeholder(r) }
      t[key] = e
      leaves[key] = leaves[key] or {}
      table.insert(leaves[key], e)
    end
    return t
  end
  local s = letters(nil)
  s.label = "launch"
  -- docs/KEYBINDINGS.md's rows (bin/gen-keys.lua, #272): s is one row of
  -- normal mode's table, the placements one of the launch substate's
  s.row = "`s`"
  s.doc = "the [launch substate](#launch-substate): one letter per default app (`s w` the browser, `s o w` it on "
    .. "a new line below)"
  for i, p in ipairs(roles.PLACES) do
    local sub = letters(p.key)
    sub.label = p.label
    sub.row = "`s` + `a` `A` `I` `o` `O` + a role"
    if i == 1 then sub.doc = "the role's app, placed as `a` `A` `I` `o` `O` place a launch" end
    s[p.key] = sub
  end
  shared.launch = leaves
  return { s = s }
end

return M
