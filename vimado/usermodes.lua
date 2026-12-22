-- vimado/usermodes.lua — whole user modes from the `modes` knob (#656, ADR 0029):
-- a keytable of the user's own actions, entered from a combo or a key path
-- under normal mode. Plain data in, keytables out: the actions are the
-- { label, run } ones of `mode_keys` (vimado/bindings.lua user_merge runs them
-- through vimado/userkeys.lua, so a raising one is guarded). Pure; vimado/init.lua
-- registers the result on vimado/modes.lua.
local bindings = require("vimado.bindings")

local M = {}

-- modes: the `modes` knob. runner: vimado/userkeys.run. enter(name): starts the
-- mode. reserved: keys every mode keeps (Escape, ?, the keyhint key).
-- -> plans, msgs. A plan, in name order:
--   { name, label, keytable, timeout, combo = "mod+y" | nil, path_frag = { ... } | nil }
-- combo: the global key that enters it (vimado/modes.lua entry_key); path_frag:
-- the fragment to merge into normal's keytable for a key-path entry, with
-- M.path_prefix(name) as its message prefix. msgs: the keys skipped (a clash,
-- a key every mode keeps) and the modes left unbound, for the startup toast.
function M.plan(modes, runner, enter, reserved)
  local names = {}
  for name in pairs(modes or {}) do names[#names + 1] = name end
  table.sort(names)
  local plans, msgs = {}, {}
  for _, name in ipairs(names) do
    local def = modes[name]
    local label = def.label or name
    -- the keytable's own entries only: user_merge walks `keys` into it
    local kt = { label = label, timeout = def.timeout }
    for _, m in ipairs(bindings.user_merge(kt, def.keys, name, runner, reserved, "modes." .. name .. ".keys")) do
      msgs[#msgs + 1] = m
    end
    if not M.has_keys(kt) then
      msgs[#msgs + 1] = ("modes.%s: no key could be bound; mode not registered"):format(name)
    else
      local plan = { name = name, label = label, keytable = kt }
      if type(def.enter) == "string" then
        plan.combo = def.enter
      else
        -- the action that enters it sits at the path under normal mode
        local frag = {}
        local node = frag
        for i, k in ipairs(def.enter) do
          if i == #def.enter then
            node[k] = { label = label .. " mode", run = function() enter(name) end }
          else
            node[k] = {}
            node = node[k]
          end
        end
        plan.path_frag = frag
      end
      plans[#plans + 1] = plan
    end
  end
  return plans, msgs
end

-- does keytable kt bind a key of its own (not label / timeout)?
function M.has_keys(kt)
  for k in pairs(kt) do
    if k ~= "label" and k ~= "timeout" then return true end
  end
  return false
end

function M.path_prefix(name) return "modes." .. name .. ".enter" end

return M
